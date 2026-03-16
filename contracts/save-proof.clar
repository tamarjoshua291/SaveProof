;; SaveProof - Proof-of-Savings Smart Contract
;; A decentralized savings commitment verification system

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-GOAL-AMOUNT u10000000) ;; 10 STX in micro-STX
(define-constant MAX-GOAL-DURATION u1051200) ;; 2 years in blocks (~10 min per block)
(define-constant MIN-GOAL-DURATION u1440) ;; 1 day in blocks
(define-constant MAX-GOALS-PER-USER u10)
(define-constant REWARD-POOL-PERCENTAGE u3) ;; 3% reward for completed goals
(define-constant EARLY-WITHDRAWAL-PENALTY-MIN u5) ;; 5% minimum penalty
(define-constant EARLY-WITHDRAWAL-PENALTY-MAX u15) ;; 15% maximum penalty

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-GOAL-NOT-FOUND (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-INVALID-DURATION (err u103))
(define-constant ERR-GOAL-ALREADY-COMPLETED (err u104))
(define-constant ERR-GOAL-NOT-ACTIVE (err u105))
(define-constant ERR-INSUFFICIENT-BALANCE (err u106))
(define-constant ERR-MAX-GOALS-REACHED (err u107))
(define-constant ERR-GOAL-EXPIRED (err u108))
(define-constant ERR-INVALID-GOAL-ID (err u109))
(define-constant ERR-TRANSFER-FAILED (err u110))

;; Data structures
(define-map savings-goals
    { goal-id: uint }
    {
        owner: principal,
        target-amount: uint,
        current-amount: uint,
        start-block: uint,
        end-block: uint,
        goal-name: (string-ascii 100),
        status: (string-ascii 20),
        reward-earned: uint,
        penalty-applied: uint,
        completion-block: (optional uint)
    }
)

(define-map user-profiles
    { user: principal }
    {
        total-goals-created: uint,
        total-goals-completed: uint,
        total-amount-saved: uint,
        reputation-score: uint,
        active-goals: (list 10 uint)
    }
)

(define-map goal-deposits
    { goal-id: uint, deposit-id: uint }
    {
        amount: uint,
        block-height: uint,
        depositor: principal
    }
)

(define-map goal-deposit-counters
    { goal-id: uint }
    { counter: uint }
)

;; Global variables
(define-data-var next-goal-id uint u1)
(define-data-var total-goals-created uint u0)
(define-data-var total-amount-locked uint u0)
(define-data-var reward-pool-balance uint u0)

;; Helper functions
(define-private (is-goal-owner (goal-id uint) (user principal))
    (match (map-get? savings-goals { goal-id: goal-id })
        goal (is-eq (get owner goal) user)
        false
    )
)

(define-private (get-user-active-goals (user principal))
    (default-to (list) 
        (get active-goals 
            (map-get? user-profiles { user: user })
        )
    )
)

(define-private (calculate-penalty-percentage (goal-id uint))
    (match (map-get? savings-goals { goal-id: goal-id })
        goal 
        (let (
            (blocks-remaining (- (get end-block goal) stacks-block-height))
            (total-duration (- (get end-block goal) (get start-block goal)))
            (time-ratio (/ (* blocks-remaining u100) total-duration))
        )
        ;; Higher penalty for early withdrawal (inversely proportional to time remaining)
        (+ EARLY-WITHDRAWAL-PENALTY-MIN 
           (/ (* time-ratio (- EARLY-WITHDRAWAL-PENALTY-MAX EARLY-WITHDRAWAL-PENALTY-MIN)) u100))
        )
        u0
    )
)

(define-private (calculate-reward-amount (goal-id uint))
    (match (map-get? savings-goals { goal-id: goal-id })
        goal 
        (let (
            (target (get target-amount goal))
            (completion-time (- (get end-block goal) (get start-block goal)))
            (blocks-used (- (default-to stacks-block-height (get completion-block goal)) (get start-block goal)))
        )
        ;; Reward based on completion speed and amount
        (if (<= blocks-used (/ completion-time u2)) ;; Completed in first half of timeline
            (/ (* target REWARD-POOL-PERCENTAGE) u100)
            (/ (* target (/ REWARD-POOL-PERCENTAGE u2)) u100) ;; Half reward for slower completion
        )
        )
        u0
    )
)

(define-private (update-user-active-goals (user principal) (goal-id uint) (action (string-ascii 10)))
    (let (
        (current-profile (default-to 
                    { total-goals-created: u0, total-goals-completed: u0, 
                      total-amount-saved: u0, reputation-score: u0, active-goals: (list) }
                    (map-get? user-profiles { user: user })
                ))
        (current-goals (get active-goals current-profile))
        (updated-goals 
            (if (is-eq action "add")
                (unwrap-panic (as-max-len? (append current-goals goal-id) u10))
                ;; For remove, we'll just mark it complete in the goal map instead of removing from list
                current-goals
            )
        )
    )
        (map-set user-profiles { user: user }
            (merge current-profile { active-goals: updated-goals })
        )
    )
)

;; Public functions

;; Create a new savings goal
(define-public (create-savings-goal (target-amount uint) (duration-blocks uint) (goal-name (string-ascii 100)))
    (let (
        (goal-id (var-get next-goal-id))
        (user-goals (get-user-active-goals tx-sender))
    )
    ;; Validate inputs
    (asserts! (>= target-amount MIN-GOAL-AMOUNT) ERR-INVALID-AMOUNT)
    (asserts! (and (>= duration-blocks MIN-GOAL-DURATION) (<= duration-blocks MAX-GOAL-DURATION)) ERR-INVALID-DURATION)
    (asserts! (< (len user-goals) MAX-GOALS-PER-USER) ERR-MAX-GOALS-REACHED)
    
    ;; Create the goal
    (map-set savings-goals { goal-id: goal-id }
        {
            owner: tx-sender,
            target-amount: target-amount,
            current-amount: u0,
            start-block: stacks-block-height,
            end-block: (+ stacks-block-height duration-blocks),
            goal-name: goal-name,
            status: "active",
            reward-earned: u0,
            penalty-applied: u0,
            completion-block: none
        }
    )
    
    ;; Initialize deposit counter
    (map-set goal-deposit-counters { goal-id: goal-id } { counter: u0 })
    
    ;; Update user profile
    (map-set user-profiles { user: tx-sender }
        (merge 
            (default-to 
                { total-goals-created: u0, total-goals-completed: u0, 
                  total-amount-saved: u0, reputation-score: u0, active-goals: (list) }
                (map-get? user-profiles { user: tx-sender })
            )
            { total-goals-created: (+ (default-to u0 (get total-goals-created (map-get? user-profiles { user: tx-sender }))) u1) }
        )
    )
    
    ;; Update active goals
    (update-user-active-goals tx-sender goal-id "add")
    
    ;; Update global counters
    (var-set next-goal-id (+ goal-id u1))
    (var-set total-goals-created (+ (var-get total-goals-created) u1))
    
    (ok goal-id)
    )
)

;; Deposit STX to a savings goal
(define-public (deposit-to-goal (goal-id uint) (amount uint))
    (let (
        (goal (unwrap! (map-get? savings-goals { goal-id: goal-id }) ERR-GOAL-NOT-FOUND))
        (deposit-counter (default-to u0 (get counter (map-get? goal-deposit-counters { goal-id: goal-id }))))
        (new-deposit-id (+ deposit-counter u1))
    )
    ;; Validate goal and amount
    (asserts! (is-eq (get status goal) "active") ERR-GOAL-NOT-ACTIVE)
    (asserts! (< stacks-block-height (get end-block goal)) ERR-GOAL-EXPIRED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    
    ;; Transfer STX to contract
    (unwrap! (stx-transfer? amount tx-sender (as-contract tx-sender)) ERR-TRANSFER-FAILED)
    
    ;; Record the deposit
    (map-set goal-deposits { goal-id: goal-id, deposit-id: new-deposit-id }
        {
            amount: amount,
            block-height: stacks-block-height,
            depositor: tx-sender
        }
    )
    
    ;; Update deposit counter
    (map-set goal-deposit-counters { goal-id: goal-id } { counter: new-deposit-id })
    
    ;; Update goal current amount
    (map-set savings-goals { goal-id: goal-id }
        (merge goal { current-amount: (+ (get current-amount goal) amount) })
    )
    
    ;; Update global locked amount
    (var-set total-amount-locked (+ (var-get total-amount-locked) amount))
    
    ;; Check if goal is completed
    (if (>= (+ (get current-amount goal) amount) (get target-amount goal))
        (complete-goal goal-id)
        (ok amount)
    )
    )
)

;; Complete a savings goal
(define-public (complete-goal (goal-id uint))
    (let (
        (goal (unwrap! (map-get? savings-goals { goal-id: goal-id }) ERR-GOAL-NOT-FOUND))
        (reward-amount (calculate-reward-amount goal-id))
    )
    ;; Validate goal ownership and status
    (asserts! (is-goal-owner goal-id tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status goal) "active") ERR-GOAL-ALREADY-COMPLETED)
    (asserts! (>= (get current-amount goal) (get target-amount goal)) ERR-INSUFFICIENT-BALANCE)
    
    ;; Calculate total payout (original amount + reward)
    (let ((total-payout (+ (get current-amount goal) reward-amount)))
        ;; Transfer funds back to user
        (unwrap! (as-contract (stx-transfer? total-payout tx-sender (get owner goal))) ERR-TRANSFER-FAILED)
        
        ;; Update goal status
        (map-set savings-goals { goal-id: goal-id }
            (merge goal {
                status: "completed",
                reward-earned: reward-amount,
                completion-block: (some stacks-block-height)
            })
        )
        
        ;; Update user profile
        (let ((user-profile (default-to 
                { total-goals-created: u0, total-goals-completed: u0, 
                  total-amount-saved: u0, reputation-score: u0, active-goals: (list) }
                (map-get? user-profiles { user: (get owner goal) })
            )))
            (map-set user-profiles { user: (get owner goal) }
                (merge user-profile {
                    total-goals-completed: (+ (get total-goals-completed user-profile) u1),
                    total-amount-saved: (+ (get total-amount-saved user-profile) (get target-amount goal)),
                    reputation-score: (+ (get reputation-score user-profile) u10)
                })
            )
        )
        
        ;; Remove from active goals
        (update-user-active-goals (get owner goal) goal-id "remove")
        
        ;; Update global counters
        (var-set total-amount-locked (- (var-get total-amount-locked) (get current-amount goal)))
        
        (ok total-payout)
    )
    )
)

;; Emergency withdrawal with penalty
(define-public (withdraw-from-goal (goal-id uint))
    (let (
        (goal (unwrap! (map-get? savings-goals { goal-id: goal-id }) ERR-GOAL-NOT-FOUND))
        (penalty-percentage (calculate-penalty-percentage goal-id))
        (penalty-amount (/ (* (get current-amount goal) penalty-percentage) u100))
        (withdrawal-amount (- (get current-amount goal) penalty-amount))
    )
    ;; Validate goal ownership and status
    (asserts! (is-goal-owner goal-id tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status goal) "active") ERR-GOAL-NOT-ACTIVE)
    (asserts! (> (get current-amount goal) u0) ERR-INSUFFICIENT-BALANCE)
    
    ;; Transfer remaining funds to user (minus penalty)
    (unwrap! (as-contract (stx-transfer? withdrawal-amount tx-sender (get owner goal))) ERR-TRANSFER-FAILED)
    
    ;; Add penalty to reward pool
    (var-set reward-pool-balance (+ (var-get reward-pool-balance) penalty-amount))
    
    ;; Update goal status
    (map-set savings-goals { goal-id: goal-id }
        (merge goal {
            status: "withdrawn",
            penalty-applied: penalty-amount
        })
    )
    
    ;; Remove from active goals
    (update-user-active-goals (get owner goal) goal-id "remove")
    
    ;; Update global counters
    (var-set total-amount-locked (- (var-get total-amount-locked) (get current-amount goal)))
    
    (ok withdrawal-amount)
    )
)

;; Read-only functions

;; Get goal information
(define-read-only (get-goal-info (goal-id uint))
    (map-get? savings-goals { goal-id: goal-id })
)

;; Get user profile
(define-read-only (get-user-profile (user principal))
    (map-get? user-profiles { user: user })
)

;; Get goal proof (cryptographic verification)
(define-read-only (get-goal-proof (goal-id uint))
    (match (map-get? savings-goals { goal-id: goal-id })
        goal 
        (some {
            goal-id: goal-id,
            owner: (get owner goal),
            target-amount: (get target-amount goal),
            current-amount: (get current-amount goal),
            start-block: (get start-block goal),
            status: (get status goal),
            proof-hash: (sha256 (concat 
                (concat
                    (unwrap-panic (to-consensus-buff? goal-id))
                    (unwrap-panic (to-consensus-buff? (get owner goal)))
                )
                (concat
                    (unwrap-panic (to-consensus-buff? (get target-amount goal)))
                    (unwrap-panic (to-consensus-buff? (get start-block goal)))
                )
            ))
        })
        none
    )
)

;; Get deposit history for a goal
(define-read-only (get-deposit-info (goal-id uint) (deposit-id uint))
    (map-get? goal-deposits { goal-id: goal-id, deposit-id: deposit-id })
)

;; Get contract statistics
(define-read-only (get-contract-stats)
    {
        total-goals-created: (var-get total-goals-created),
        total-amount-locked: (var-get total-amount-locked),
        reward-pool-balance: (var-get reward-pool-balance),
        next-goal-id: (var-get next-goal-id)
    }
)

;; Get goal progress percentage
(define-read-only (get-goal-progress (goal-id uint))
    (match (map-get? savings-goals { goal-id: goal-id })
        goal 
        (let (
            (progress (/ (* (get current-amount goal) u100) (get target-amount goal)))
        )
            (some { 
                goal-id: goal-id,
                progress-percentage: progress,
                current-amount: (get current-amount goal),
                target-amount: (get target-amount goal),
                blocks-remaining: (if (> (get end-block goal) stacks-block-height) 
                                    (- (get end-block goal) stacks-block-height) u0),
                is-expired: (> stacks-block-height (get end-block goal))
            })
        )
        none
    )
)

;; Validate goal requirements
(define-read-only (validate-goal-params (target-amount uint) (duration-blocks uint))
    {
        valid-amount: (>= target-amount MIN-GOAL-AMOUNT),
        valid-duration: (and (>= duration-blocks MIN-GOAL-DURATION) (<= duration-blocks MAX-GOAL-DURATION)),
        min-amount: MIN-GOAL-AMOUNT,
        max-duration: MAX-GOAL-DURATION,
        min-duration: MIN-GOAL-DURATION
    }
)
