# Emergency Fund Builder Smart Contract

A Clarity smart contract for building and managing emergency funds on the Stacks blockchain with goal tracking, withdrawal rules, and emergency access features.

## Overview

The Emergency Fund Builder enables users to:
- Create personalized emergency savings funds with custom goals
- Make secure deposits with automatic progress tracking
- Access funds through regular or emergency withdrawals
- Lock funds for added security
- Track complete withdrawal history

## Key Features

### 1. Fund Management
- **Create Fund**: Set a savings goal and monthly contribution target
- **Deposit**: Add funds to your emergency savings (minimum 1 STX)
- **Update Goal**: Adjust your savings target as needs change
- **Lock/Unlock**: Secure your fund from accidental withdrawals

### 2. Withdrawal Options

#### Regular Withdrawal
- Available only after reaching your savings goal
- Limited to 20% of balance per withdrawal
- No fees applied
- Requires goal completion

#### Emergency Withdrawal
- Instant access in urgent situations
- 5% fee applied to withdrawal amount
- 24-hour cooldown between emergency withdrawals
- Available regardless of goal status

### 3. Progress Tracking
- Real-time goal completion percentage
- Total deposited and withdrawn amounts
- Remaining amount to reach goal
- Complete withdrawal history with timestamps

## Contract Constants

| Constant | Value | Description |
|----------|-------|-------------|
| `minimum-deposit` | 1 STX | Minimum deposit amount |
| `emergency-cooldown-blocks` | 144 blocks | ~24 hours between emergency withdrawals |
| `withdrawal-percentage` | 20% | Maximum regular withdrawal per transaction |
| `emergency-fee-percentage` | 5% | Fee for emergency withdrawals |

## Functions

### Public Functions

#### `create-fund`
```clarity
(create-fund (goal-amount uint) (monthly-contribution uint))
```
Creates a new emergency fund with specified goal and monthly contribution target.

**Parameters:**
- `goal-amount`: Target savings amount in microSTX
- `monthly-contribution`: Planned monthly contribution amount

**Returns:** `(ok true)` on success

---

#### `deposit`
```clarity
(deposit (amount uint))
```
Deposits STX into your emergency fund.

**Parameters:**
- `amount`: Amount to deposit in microSTX (minimum 1 STX)

**Returns:** `(ok new-balance)` - Updated balance after deposit

---

#### `regular-withdrawal`
```clarity
(regular-withdrawal (amount uint))
```
Withdraws funds after goal is reached (max 20% per withdrawal).

**Parameters:**
- `amount`: Amount to withdraw in microSTX

**Requirements:**
- Goal must be reached
- Amount ≤ 20% of current balance
- Fund must not be locked

**Returns:** `(ok amount)` - Withdrawn amount

---

#### `emergency-withdrawal`
```clarity
(emergency-withdrawal (amount uint))
```
Emergency withdrawal with 5% fee and 24-hour cooldown.

**Parameters:**
- `amount`: Amount to withdraw in microSTX

**Requirements:**
- 24 hours since last emergency withdrawal
- Fund must not be locked

**Returns:** `(ok net-amount)` - Amount after fee deduction

---

#### `update-goal`
```clarity
(update-goal (new-goal uint))
```
Updates your savings goal amount.

---

#### `update-monthly-contribution`
```clarity
(update-monthly-contribution (new-amount uint))
```
Updates your planned monthly contribution amount.

---

#### `lock-fund` / `unlock-fund`
```clarity
(lock-fund)
(unlock-fund)
```
Locks or unlocks your fund to prevent/allow withdrawals.

---

### Read-Only Functions

#### `get-fund-details`
```clarity
(get-fund-details (user principal))
```
Returns complete fund information for a user.

**Returns:**
```clarity
{
  balance: uint,
  goal-amount: uint,
  total-deposited: uint,
  total-withdrawn: uint,
  created-at: uint,
  last-emergency-withdrawal: uint,
  goal-reached: bool,
  is-locked: bool,
  monthly-contribution: uint
}
```

---

#### `get-balance`
```clarity
(get-balance (user principal))
```
Returns current balance for a user's fund.

---

#### `get-progress`
```clarity
(get-progress (user principal))
```
Returns goal completion progress.

**Returns:**
```clarity
{
  percentage: uint,  // Progress percentage (0-100+)
  remaining: uint    // Amount remaining to reach goal
}
```

---

#### `can-make-emergency-withdrawal`
```clarity
(can-make-emergency-withdrawal (user principal))
```
Checks if user can make an emergency withdrawal.

---

#### `get-withdrawal-history`
```clarity
(get-withdrawal-history (user principal) (withdrawal-id uint))
```
Retrieves specific withdrawal details.

---

#### `get-contract-stats`
```clarity
(get-contract-stats)
```
Returns global contract statistics.

**Returns:**
```clarity
{
  total-funds-locked: uint,
  total-users: uint,
  emergency-fee: uint
}
```

---

#### `get-user-withdrawal-count`
```clarity
(get-user-withdrawal-count (user principal))
```
Returns total number of withdrawals made by a user.

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | `err-owner-only` | Operation restricted to contract owner |
| u101 | `err-not-found` | Fund does not exist |
| u102 | `err-insufficient-balance` | Insufficient balance for withdrawal |
| u103 | `err-goal-not-met` | Goal not reached for regular withdrawal |
| u104 | `err-invalid-amount` | Invalid amount provided |
| u105 | `err-emergency-cooldown` | Emergency cooldown period not elapsed |
| u106 | `err-already-exists` | Fund already exists for user |
| u107 | `err-withdrawal-limit` | Exceeds withdrawal limit (20%) |
| u108 | `err-fund-locked` | Fund is locked |

## Usage Example

```clarity
;; Create emergency fund with 1000 STX goal
(contract-call? .emergency-fund create-fund u1000000000 u50000000)

;; Deposit 100 STX
(contract-call? .emergency-fund deposit u100000000)

;; Check progress
(contract-call? .emergency-fund get-progress tx-sender)

;; Regular withdrawal (after goal reached)
(contract-call? .emergency-fund regular-withdrawal u10000000)

;; Emergency withdrawal (5% fee applied)
(contract-call? .emergency-fund emergency-withdrawal u20000000)

;; Lock fund for security
(contract-call? .emergency-fund lock-fund)
```

## Security Considerations

1. **Withdrawal Limits**: Regular withdrawals capped at 20% to prevent rapid fund depletion
2. **Emergency Cooldown**: 24-hour cooldown prevents abuse of emergency withdrawals
3. **Fund Locking**: Users can lock funds to prevent accidental or unauthorized access
4. **Fee Structure**: 5% emergency fee discourages non-emergency use
5. **Minimum Deposit**: Prevents spam transactions

## Best Practices

1. **Set Realistic Goals**: Base your goal on 3-6 months of expenses
2. **Regular Deposits**: Stick to your monthly contribution plan
3. **Lock When Full**: Lock your fund once goal is reached to prevent accidental withdrawals
4. **Emergency Use Only**: Reserve emergency withdrawals for genuine emergencies due to fees
5. **Track Progress**: Regularly check progress to stay motivated

## Admin Functions

### `set-emergency-fee`
```clarity
(set-emergency-fee (new-fee uint))
```
Updates the emergency withdrawal fee (max 10%, owner only).
