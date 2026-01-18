;; logistics-router
;; Routing and orchestration contract for logistics interactions
;; Manages shipment lifecycle, carrier assignments, and delivery tracking

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-SHIPMENT-NOT-FOUND (err u101))
(define-constant ERR-INVALID-STATUS (err u102))
(define-constant ERR-ALREADY-ASSIGNED (err u103))
(define-constant ERR-NOT-CARRIER (err u104))
(define-constant ERR-INVALID-WEIGHT (err u105))
(define-constant ERR-INVALID-DESTINATION (err u106))
(define-constant ERR-SHIPMENT-COMPLETED (err u107))

;; Shipment Status
(define-constant STATUS-CREATED u1)
(define-constant STATUS-ASSIGNED u2)
(define-constant STATUS-IN-TRANSIT u3)
(define-constant STATUS-DELIVERED u4)
(define-constant STATUS-CANCELLED u5)

;; Data Variables
(define-data-var shipment-count uint u0)
(define-data-var carrier-count uint u0)
(define-data-var route-count uint u0)

;; Data Maps

;; Shipment records
(define-map shipments
    uint
    {
        sender: principal,
        recipient: principal,
        carrier: (optional principal),
        origin-hash: (buff 32),
        destination-hash: (buff 32),
        weight: uint,
        status: uint,
        created-at: uint,
        updated-at: uint,
        delivered-at: (optional uint)
    }
)

;; Carrier registry
(define-map carriers
    principal
    {
        active: bool,
        shipments-delivered: uint,
        reputation-score: uint,
        registered-at: uint
    }
)

;; Route tracking
(define-map routes
    uint
    {
        shipment-id: uint,
        carrier: principal,
        checkpoint-hash: (buff 32),
        timestamp: uint,
        status: uint
    }
)

;; Shipment assignments
(define-map carrier-shipments
    {carrier: principal, shipment-id: uint}
    bool
)

;; Delivery proofs
(define-map delivery-proofs
    uint
    {
        proof-hash: (buff 32),
        delivered-by: principal,
        signature-hash: (buff 32),
        timestamp: uint
    }
)

;; Read-only functions

(define-read-only (get-shipment (shipment-id uint))
    (map-get? shipments shipment-id)
)

(define-read-only (get-carrier (carrier principal))
    (map-get? carriers carrier)
)

(define-read-only (get-route (route-id uint))
    (map-get? routes route-id)
)

(define-read-only (get-delivery-proof (shipment-id uint))
    (map-get? delivery-proofs shipment-id)
)

(define-read-only (is-carrier-registered (carrier principal))
    (match (map-get? carriers carrier)
        carrier-data (get active carrier-data)
        false
    )
)

(define-read-only (has-carrier-shipment (carrier principal) (shipment-id uint))
    (default-to false (map-get? carrier-shipments {carrier: carrier, shipment-id: shipment-id}))
)

(define-read-only (get-shipment-count)
    (ok (var-get shipment-count))
)

(define-read-only (get-carrier-count)
    (ok (var-get carrier-count))
)

(define-read-only (get-route-count)
    (ok (var-get route-count))
)

;; Public functions

;; Register as a carrier
(define-public (register-carrier)
    (let
        (
            (caller tx-sender)
        )
        (asserts! (is-none (map-get? carriers caller)) ERR-ALREADY-ASSIGNED)
        (map-set carriers caller {
            active: true,
            shipments-delivered: u0,
            reputation-score: u100,
            registered-at: stacks-block-height
        })
        (var-set carrier-count (+ (var-get carrier-count) u1))
        (ok true)
    )
)

;; Create a new shipment
(define-public (create-shipment
    (recipient principal)
    (origin-hash (buff 32))
    (destination-hash (buff 32))
    (weight uint))
    (let
        (
            (shipment-id (var-get shipment-count))
            (caller tx-sender)
        )
        (asserts! (> weight u0) ERR-INVALID-WEIGHT)
        (asserts! (not (is-eq caller recipient)) ERR-INVALID-DESTINATION)
        
        (map-set shipments shipment-id {
            sender: caller,
            recipient: recipient,
            carrier: none,
            origin-hash: origin-hash,
            destination-hash: destination-hash,
            weight: weight,
            status: STATUS-CREATED,
            created-at: stacks-block-height,
            updated-at: stacks-block-height,
            delivered-at: none
        })
        
        (var-set shipment-count (+ shipment-id u1))
        (ok shipment-id)
    )
)

;; Assign carrier to shipment
(define-public (assign-carrier (shipment-id uint) (carrier principal))
    (let
        (
            (shipment (unwrap! (map-get? shipments shipment-id) ERR-SHIPMENT-NOT-FOUND))
            (carrier-info (unwrap! (map-get? carriers carrier) ERR-NOT-CARRIER))
            (caller tx-sender)
        )
        (asserts! (is-eq caller (get sender shipment)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status shipment) STATUS-CREATED) ERR-INVALID-STATUS)
        (asserts! (get active carrier-info) ERR-NOT-CARRIER)
        
        (map-set shipments shipment-id (merge shipment {
            carrier: (some carrier),
            status: STATUS-ASSIGNED,
            updated-at: stacks-block-height
        }))
        
        (map-set carrier-shipments {carrier: carrier, shipment-id: shipment-id} true)
        (ok true)
    )
)

;; Mark shipment as in-transit
(define-public (mark-in-transit (shipment-id uint))
    (let
        (
            (shipment (unwrap! (map-get? shipments shipment-id) ERR-SHIPMENT-NOT-FOUND))
            (caller tx-sender)
            (assigned-carrier (unwrap! (get carrier shipment) ERR-NOT-CARRIER))
        )
        (asserts! (is-eq caller assigned-carrier) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status shipment) STATUS-ASSIGNED) ERR-INVALID-STATUS)
        
        (map-set shipments shipment-id (merge shipment {
            status: STATUS-IN-TRANSIT,
            updated-at: stacks-block-height
        }))
        
        (ok true)
    )
)

;; Add route checkpoint
(define-public (add-checkpoint (shipment-id uint) (checkpoint-hash (buff 32)))
    (let
        (
            (shipment (unwrap! (map-get? shipments shipment-id) ERR-SHIPMENT-NOT-FOUND))
            (caller tx-sender)
            (assigned-carrier (unwrap! (get carrier shipment) ERR-NOT-CARRIER))
            (route-id (var-get route-count))
        )
        (asserts! (is-eq caller assigned-carrier) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status shipment) STATUS-IN-TRANSIT) ERR-INVALID-STATUS)
        
        (map-set routes route-id {
            shipment-id: shipment-id,
            carrier: caller,
            checkpoint-hash: checkpoint-hash,
            timestamp: stacks-block-height,
            status: STATUS-IN-TRANSIT
        })
        
        (var-set route-count (+ route-id u1))
        (ok route-id)
    )
)

;; Complete delivery
(define-public (complete-delivery (shipment-id uint) (proof-hash (buff 32)) (signature-hash (buff 32)))
    (let
        (
            (shipment (unwrap! (map-get? shipments shipment-id) ERR-SHIPMENT-NOT-FOUND))
            (caller tx-sender)
            (assigned-carrier (unwrap! (get carrier shipment) ERR-NOT-CARRIER))
            (carrier-info (unwrap! (map-get? carriers caller) ERR-NOT-CARRIER))
        )
        (asserts! (is-eq caller assigned-carrier) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status shipment) STATUS-IN-TRANSIT) ERR-INVALID-STATUS)
        
        ;; Update shipment status
        (map-set shipments shipment-id (merge shipment {
            status: STATUS-DELIVERED,
            updated-at: stacks-block-height,
            delivered-at: (some stacks-block-height)
        }))
        
        ;; Store delivery proof
        (map-set delivery-proofs shipment-id {
            proof-hash: proof-hash,
            delivered-by: caller,
            signature-hash: signature-hash,
            timestamp: stacks-block-height
        })
        
        ;; Update carrier stats
        (map-set carriers caller (merge carrier-info {
            shipments-delivered: (+ (get shipments-delivered carrier-info) u1)
        }))
        
        (ok true)
    )
)

;; Cancel shipment
(define-public (cancel-shipment (shipment-id uint))
    (let
        (
            (shipment (unwrap! (map-get? shipments shipment-id) ERR-SHIPMENT-NOT-FOUND))
            (caller tx-sender)
        )
        (asserts! (is-eq caller (get sender shipment)) ERR-NOT-AUTHORIZED)
        (asserts! (or 
            (is-eq (get status shipment) STATUS-CREATED)
            (is-eq (get status shipment) STATUS-ASSIGNED)
        ) ERR-SHIPMENT-COMPLETED)
        
        (map-set shipments shipment-id (merge shipment {
            status: STATUS-CANCELLED,
            updated-at: stacks-block-height
        }))
        
        (ok true)
    )
)

;; Update carrier reputation
(define-public (update-carrier-reputation (carrier principal) (score-delta int))
    (let
        (
            (carrier-info (unwrap! (map-get? carriers carrier) ERR-NOT-CARRIER))
            (current-score (get reputation-score carrier-info))
            (new-score (if (>= score-delta 0)
                (+ current-score (to-uint score-delta))
                (if (> current-score (to-uint (* score-delta -1)))
                    (- current-score (to-uint (* score-delta -1)))
                    u0
                )
            ))
        )
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (map-set carriers carrier (merge carrier-info {
            reputation-score: new-score
        }))
        (ok new-score)
    )
)

;; Deactivate carrier
(define-public (deactivate-carrier (carrier principal))
    (let
        (
            (carrier-info (unwrap! (map-get? carriers carrier) ERR-NOT-CARRIER))
        )
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (map-set carriers carrier (merge carrier-info {
            active: false
        }))
        (ok true)
    )
)
