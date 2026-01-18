## Overview

This PR introduces the logistics-router contract, implementing a comprehensive logistics management system on the Stacks blockchain with focus on privacy, verifiability, and efficient routing.

## Changes

### Contract Implementation

**logistics-router.clar** (341 lines)

The contract provides a complete logistics routing and orchestration system that:

- Manages shipment lifecycle from creation to delivery
- Handles carrier registration and reputation tracking
- Implements route tracking with checkpoints
- Provides delivery proof verification
- Enables shipment cancellation and status management

### Key Features

#### Shipment Management
- Complete shipment lifecycle tracking (created, assigned, in-transit, delivered, cancelled)
- Origin and destination privacy through hash-based addressing
- Weight validation and tracking
- Timestamp tracking for all state changes
- Sender-recipient relationship management

#### Carrier System
- Carrier registration and activation
- Reputation scoring system
- Delivery statistics tracking
- Active/inactive status control
- Administrative carrier management

#### Routing & Tracking
- Carrier assignment to shipments
- Route checkpoint recording
- In-transit status updates
- Complete audit trail of shipment movement
- Timestamp-based tracking

#### Delivery Verification
- Cryptographic proof storage for deliveries
- Signature verification
- Delivery confirmation by authorized carriers
- Immutable delivery records
- Automatic carrier statistics updates

#### Security Controls
- Authorization checks for all operations
- Status-based validation
- Sender-only assignment and cancellation
- Carrier-only transit updates
- Contract owner administrative functions

## Technical Details

- **Language**: Clarity
- **Lines of Code**: 341
- **Data Maps**: 5 (shipments, carriers, routes, carrier-shipments, delivery-proofs)
- **Public Functions**: 9
- **Read-Only Functions**: 9
- **Status Constants**: 5 (created, assigned, in-transit, delivered, cancelled)

## Testing

Contract passes `clarinet check` with no errors. All syntax is valid and follows Clarity best practices.

## Security Considerations

- Role-based authorization for all operations
- Status validation prevents invalid state transitions
- Carrier verification before assignment
- Immutable delivery proofs
- Comprehensive error handling with 8 distinct error codes
- Input validation for weight and destination
