;; Emergency Fund Builder Smart Contract
;; Allows users to build emergency funds with goal tracking, withdrawal rules, and emergency access

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-goal-not-met (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-emergency-cooldown (err u105))
(define-constant err-already-exists (err u106))
(define-constant err-withdrawal-limit (err u107))
(define-constant err-fund-locked (err u108))

(define-constant minimum-deposit u1000000) ;; 1 STX in microSTX
(define-constant emergency-cooldown-blocks u144) ;; ~24 hours
(define-constant withdrawal-percentage u20) ;; Max 20% per withdrawal

;; Data Variables
(define-data-var total-funds-locked uint u0)
(define-data-var total-users uint u0)
(define-data-var emergency-fee-percentage uint u5) ;; 5% emergency withdrawal fee

;; Data Maps
(define-map emergency-funds
  principal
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
)

(define-map withdrawal-history
  {user: principal, withdrawal-id: uint}
  {
    amount: uint,
    block-height: uint,
    is-emergency: bool
  }
)

(define-map user-withdrawal-count principal uint)

;; Private Functions
(define-private (calculate-fee (amount uint) (fee-percent uint))
  (/ (* amount fee-percent) u100)
)

(define-private (check-withdrawal-limit (user principal) (amount uint))
  (let (
    (fund (unwrap! (map-get? emergency-funds user) false))
    (max-withdrawal (/ (* (get balance fund) withdrawal-percentage) u100))
  )
    (<= amount max-withdrawal)
  )
)

;; Read-Only Functions
(define-read-only (get-fund-details (user principal))
  (ok (map-get? emergency-funds user))
)

(define-read-only (get-balance (user principal))
  (ok (get balance (default-to 
    {balance: u0, goal-amount: u0, total-deposited: u0, total-withdrawn: u0, 
     created-at: u0, last-emergency-withdrawal: u0, goal-reached: false, 
     is-locked: false, monthly-contribution: u0}
    (map-get? emergency-funds user))))
)

(define-read-only (get-progress (user principal))
  (let (
    (fund (unwrap! (map-get? emergency-funds user) (ok {percentage: u0, remaining: u0})))
  )
    (if (> (get goal-amount fund) u0)
      (ok {
        percentage: (/ (* (get balance fund) u100) (get goal-amount fund)),
        remaining: (if (>= (get balance fund) (get goal-amount fund)) 
                     u0 
                     (- (get goal-amount fund) (get balance fund)))
      })
      (ok {percentage: u0, remaining: u0})
    )
  )
)

(define-read-only (can-make-emergency-withdrawal (user principal))
  (let (
    (fund (unwrap! (map-get? emergency-funds user) (ok false)))
    (blocks-since-last (- block-height (get last-emergency-withdrawal fund)))
  )
    (ok (and 
      (> (get balance fund) u0)
      (>= blocks-since-last emergency-cooldown-blocks)
      (not (get is-locked fund))
    ))
  )
)

(define-read-only (get-withdrawal-history (user principal) (withdrawal-id uint))
  (ok (map-get? withdrawal-history {user: user, withdrawal-id: withdrawal-id}))
)

(define-read-only (get-contract-stats)
  (ok {
    total-funds-locked: (var-get total-funds-locked),
    total-users: (var-get total-users),
    emergency-fee: (var-get emergency-fee-percentage)
  })
)

(define-read-only (get-user-withdrawal-count (user principal))
  (ok (default-to u0 (map-get? user-withdrawal-count user)))
)

;; Public Functions
(define-public (create-fund (goal-amount uint) (monthly-contribution uint))
  (let (
    (existing-fund (map-get? emergency-funds tx-sender))
  )
    (asserts! (is-none existing-fund) err-already-exists)
    (asserts! (> goal-amount u0) err-invalid-amount)
    (asserts! (> monthly-contribution u0) err-invalid-amount)
    
    (map-set emergency-funds tx-sender {
      balance: u0,
      goal-amount: goal-amount,
      total-deposited: u0,
      total-withdrawn: u0,
      created-at: block-height,
      last-emergency-withdrawal: u0,
      goal-reached: false,
      is-locked: false,
      monthly-contribution: monthly-contribution
    })
    
    (var-set total-users (+ (var-get total-users) u1))
    (ok true)
  )
)

(define-public (deposit (amount uint))
  (let (
    (fund (unwrap! (map-get? emergency-funds tx-sender) err-not-found))
    (new-balance (+ (get balance fund) amount))
  )
    (asserts! (>= amount minimum-deposit) err-invalid-amount)
    (asserts! (not (get is-locked fund)) err-fund-locked)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set emergency-funds tx-sender (merge fund {
      balance: new-balance,
      total-deposited: (+ (get total-deposited fund) amount),
      goal-reached: (>= new-balance (get goal-amount fund))
    }))
    
    (var-set total-funds-locked (+ (var-get total-funds-locked) amount))
    (ok new-balance)
  )
)

(define-public (regular-withdrawal (amount uint))
  (let (
    (fund (unwrap! (map-get? emergency-funds tx-sender) err-not-found))
    (withdrawal-count (default-to u0 (map-get? user-withdrawal-count tx-sender)))
  )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= amount (get balance fund)) err-insufficient-balance)
    (asserts! (get goal-reached fund) err-goal-not-met)
    (asserts! (check-withdrawal-limit tx-sender amount) err-withdrawal-limit)
    (asserts! (not (get is-locked fund)) err-fund-locked)
    
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    
    (map-set emergency-funds tx-sender (merge fund {
      balance: (- (get balance fund) amount),
      total-withdrawn: (+ (get total-withdrawn fund) amount)
    }))
    
    (map-set withdrawal-history 
      {user: tx-sender, withdrawal-id: withdrawal-count}
      {amount: amount, block-height: block-height, is-emergency: false}
    )
    
    (map-set user-withdrawal-count tx-sender (+ withdrawal-count u1))
    (var-set total-funds-locked (- (var-get total-funds-locked) amount))
    (ok amount)
  )
)

(define-public (emergency-withdrawal (amount uint))
  (let (
    (fund (unwrap! (map-get? emergency-funds tx-sender) err-not-found))
    (blocks-since-last (- block-height (get last-emergency-withdrawal fund)))
    (fee (calculate-fee amount (var-get emergency-fee-percentage)))
    (net-amount (- amount fee))
    (withdrawal-count (default-to u0 (map-get? user-withdrawal-count tx-sender)))
  )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= amount (get balance fund)) err-insufficient-balance)
    (asserts! (>= blocks-since-last emergency-cooldown-blocks) err-emergency-cooldown)
    (asserts! (not (get is-locked fund)) err-fund-locked)
    
    (try! (as-contract (stx-transfer? net-amount tx-sender tx-sender)))
    
    (map-set emergency-funds tx-sender (merge fund {
      balance: (- (get balance fund) amount),
      total-withdrawn: (+ (get total-withdrawn fund) amount),
      last-emergency-withdrawal: block-height
    }))
    
    (map-set withdrawal-history 
      {user: tx-sender, withdrawal-id: withdrawal-count}
      {amount: amount, block-height: block-height, is-emergency: true}
    )
    
    (map-set user-withdrawal-count tx-sender (+ withdrawal-count u1))
    (var-set total-funds-locked (- (var-get total-funds-locked) amount))
    (ok net-amount)
  )
)

(define-public (update-goal (new-goal uint))
  (let (
    (fund (unwrap! (map-get? emergency-funds tx-sender) err-not-found))
  )
    (asserts! (> new-goal u0) err-invalid-amount)
    (asserts! (not (get is-locked fund)) err-fund-locked)
    
    (map-set emergency-funds tx-sender (merge fund {
      goal-amount: new-goal,
      goal-reached: (>= (get balance fund) new-goal)
    }))
    (ok true)
  )
)

(define-public (update-monthly-contribution (new-amount uint))
  (let (
    (fund (unwrap! (map-get? emergency-funds tx-sender) err-not-found))
  )
    (asserts! (> new-amount u0) err-invalid-amount)
    
    (map-set emergency-funds tx-sender (merge fund {
      monthly-contribution: new-amount
    }))
    (ok true)
  )
)

(define-public (lock-fund)
  (let (
    (fund (unwrap! (map-get? emergency-funds tx-sender) err-not-found))
  )
    (map-set emergency-funds tx-sender (merge fund {is-locked: true}))
    (ok true)
  )
)

(define-public (unlock-fund)
  (let (
    (fund (unwrap! (map-get? emergency-funds tx-sender) err-not-found))
  )
    (map-set emergency-funds tx-sender (merge fund {is-locked: false}))
    (ok true)
  )
)

;; Admin Functions
(define-public (set-emergency-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u10) err-invalid-amount)
    (var-set emergency-fee-percentage new-fee)
    (ok true)
  )
)