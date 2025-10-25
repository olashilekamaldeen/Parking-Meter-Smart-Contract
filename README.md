# Parking Meter Smart Contract

A decentralized parking management system built on the Stacks blockchain with automated refund capabilities and time-based pricing.

## Overview

This Clarity smart contract enables peer-to-peer parking spot rentals with automatic payment processing, refunds for early exits, and administrative controls for parking lot operators.

## Features

### Core Functionality
- **Session Management**: Start, end, and extend parking sessions
- **Smart Refunds**: Automatic refund calculation based on unused time
- **Spot Tracking**: Real-time parking spot availability monitoring
- **Flexible Pricing**: Configurable hourly rates and duration limits
- **Revenue Management**: Track earnings and withdraw funds (owner only)

### Time-Based Operations
- Uses block height for precise time tracking
- Minimum and maximum duration enforcement
- Pro-rated refunds based on actual usage time

## Contract Constants

| Constant | Description |
|----------|-------------|
| `err-owner-only` | Only contract owner can perform action |
| `err-not-found` | Session or spot not found |
| `err-already-active` | User already has active session |
| `err-insufficient-payment` | Payment amount too low |
| `err-session-ended` | Session is no longer active |
| `err-invalid-duration` | Duration outside allowed limits |
| `err-no-refund` | No refund available |

## Default Configuration

- **Rate**: 1 STX per hour (1,000,000 microSTX)
- **Minimum Duration**: 1 hour (1 block)
- **Maximum Duration**: 24 hours (24 blocks)

## Public Functions

### User Functions

#### `start-parking`
```clarity
(start-parking (spot-id uint) (duration uint))
```
Initiates a parking session by reserving a spot and paying upfront.

**Parameters:**
- `spot-id`: The parking spot number to reserve
- `duration`: How many hours to park (in blocks)

**Returns:** Session details including session ID, cost, and end time

**Requirements:**
- Spot must be available
- User must not have an active session
- Duration within allowed limits
- Sufficient STX balance for payment

---

#### `end-parking`
```clarity
(end-parking)
```
Manually ends your active parking session and releases the spot.

**Returns:** Success boolean

**Requirements:**
- User must have an active session

---

#### `request-refund`
```clarity
(request-refund)
```
Ends session early and receives a refund for unused time.

**Returns:** Refund amount and time used

**Calculation:**
```
Time Used = Current Block - Start Block
Time Remaining = End Block - Current Block
Refund = (Paid Amount / Total Duration) × Time Remaining
```

**Requirements:**
- Active session with time remaining
- Must be called before session expires

---

#### `extend-parking`
```clarity
(extend-parking (additional-duration uint))
```
Extends your current parking session by paying for additional time.

**Parameters:**
- `additional-duration`: Additional hours to add (in blocks)

**Returns:** New end time and additional cost

**Requirements:**
- Active session
- Additional duration within limits
- Sufficient STX for extension payment

---

### Read-Only Functions

#### `get-session`
```clarity
(get-session (user principal))
```
Retrieves parking session details for a user.

**Returns:**
```clarity
{
  spot-id: uint,
  start-time: uint,
  end-time: uint,
  paid-amount: uint,
  is-active: bool
}
```

---

#### `calculate-cost`
```clarity
(calculate-cost (duration uint))
```
Calculates the cost for a given parking duration.

**Returns:** Cost in microSTX

---

#### `calculate-refund`
```clarity
(calculate-refund (user principal))
```
Calculates potential refund amount without processing the refund.

**Returns:** Refund amount in microSTX

---

#### `get-spot-status`
```clarity
(get-spot-status (spot-id uint))
```
Checks if a parking spot is occupied and by whom.

**Returns:**
```clarity
{
  is-occupied: bool,
  occupied-by: (optional principal)
}
```

---

#### `get-total-revenue`
Returns total revenue collected by the contract.

#### `get-total-sessions`
Returns total number of parking sessions created.

#### `get-rate-per-hour`
Returns current hourly rate in microSTX.

---

### Admin Functions (Owner Only)

#### `set-rate`
```clarity
(set-rate (new-rate uint))
```
Updates the hourly parking rate.

---

#### `set-duration-limits`
```clarity
(set-duration-limits (min uint) (max uint))
```
Sets minimum and maximum allowed parking durations.

---

#### `initialize-spot`
```clarity
(initialize-spot (spot-id uint))
```
Creates a new parking spot in the system.

---

#### `withdraw-revenue`
```clarity
(withdraw-revenue (amount uint))
```
Withdraws STX from contract to owner's wallet.

---

## Usage Examples

### Starting a Parking Session
```clarity
;; Park in spot #5 for 3 hours
(contract-call? .parking-meter start-parking u5 u3)
;; Cost: 3 STX (3,000,000 microSTX)
```

### Requesting a Refund
```clarity
;; If you paid for 5 hours but used only 2 hours
(contract-call? .parking-meter request-refund)
;; Refund: ~3 STX for 3 unused hours
```

### Extending Your Session
```clarity
;; Add 2 more hours to current session
(contract-call? .parking-meter extend-parking u2)
;; Additional cost: 2 STX
```

### Checking Your Session
```clarity
(contract-call? .parking-meter get-session tx-sender)
```

## Revenue Model

The contract automatically:
1. Collects payment upfront when parking starts
2. Holds funds in contract during session
3. Processes refunds proportionally based on actual usage
4. Tracks net revenue (total collected - refunds issued)
5. Allows owner to withdraw accumulated revenue

## Security Features

- **No Double Booking**: Users cannot start a new session while one is active
- **Spot Protection**: Occupied spots cannot be re-assigned
- **Payment Verification**: All payments are validated before session creation
- **Owner Privileges**: Critical functions restricted to contract deployer
- **Refund Protection**: Refunds only available for active, unexpired sessions

## Testing Checklist

- [ ] Start parking with valid parameters
- [ ] Attempt to park in occupied spot (should fail)
- [ ] Request refund mid-session
- [ ] Extend parking session
- [ ] End parking session manually
- [ ] Attempt refund after session ends (should fail)
- [ ] Owner withdraws revenue
- [ ] Non-owner attempts admin function (should fail)

## Error Handling

All functions return descriptive error codes:
- Check return values for `(ok ...)` or `(err uXXX)`
- Use `unwrap!` or `try!` for proper error propagation
- Errors are constants defined at contract start

## Deployment Steps

1. Deploy contract to Stacks blockchain
2. Initialize parking spots using `initialize-spot`
3. Configure rates and limits if defaults need adjustment
4. Contract is ready for user interactions

