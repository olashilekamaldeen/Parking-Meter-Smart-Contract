;; Parking Meter with Refunds Smart Contract
;; A decentralized parking management system with refund capabilities

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-active (err u102))
(define-constant err-insufficient-payment (err u103))
(define-constant err-session-ended (err u104))
(define-constant err-invalid-duration (err u105))
(define-constant err-no-refund (err u106))
(define-constant err-transfer-failed (err u107))

;; Data Variables
(define-data-var rate-per-hour uint u1000000) ;; 1 STX per hour in microSTX
(define-data-var min-duration uint u1) ;; Minimum 1 hour
(define-data-var max-duration uint u24) ;; Maximum 24 hours
(define-data-var total-revenue uint u0)
(define-data-var total-sessions uint u0)

;; Data Maps
(define-map parking-sessions
    { user: principal }
    {
        spot-id: uint,
        start-time: uint,
        end-time: uint,
        paid-amount: uint,
        is-active: bool
    }
)

(define-map parking-spots
    { spot-id: uint }
    {
        is-occupied: bool,
        occupied-by: (optional principal)
    }
)

(define-map refund-history
    { user: principal, session-id: uint }
    {
        refund-amount: uint,
        refund-time: uint,
        original-payment: uint
    }
)

;; Read-only functions
(define-read-only (get-rate-per-hour)
    (ok (var-get rate-per-hour))
)

(define-read-only (get-session (user principal))
    (ok (map-get? parking-sessions { user: user }))
)

(define-read-only (get-spot-status (spot-id uint))
    (ok (map-get? parking-spots { spot-id: spot-id }))
)

(define-read-only (get-total-revenue)
    (ok (var-get total-revenue))
)

(define-read-only (get-total-sessions)
    (ok (var-get total-sessions))
)

(define-read-only (calculate-cost (duration uint))
    (let ((rate (var-get rate-per-hour)))
        (ok (* rate duration))
    )
)

(define-read-only (calculate-refund (user principal))
    (let ((session (unwrap! (map-get? parking-sessions { user: user }) err-not-found)))
        (let (
            (current-time block-height)
            (start-time (get start-time session))
            (end-time (get end-time session))
            (paid-amount (get paid-amount session))
            (is-active (get is-active session))
        )
            (if (and is-active (< current-time end-time))
                (let (
                    (time-used (- current-time start-time))
                    (total-time (- end-time start-time))
                    (time-remaining (- end-time current-time))
                    (cost-per-block (/ paid-amount total-time))
                    (refund-amount (* cost-per-block time-remaining))
                )
                    (ok refund-amount)
                )
                (ok u0)
            )
        )
    )
)

(define-read-only (get-refund-history (user principal) (session-id uint))
    (ok (map-get? refund-history { user: user, session-id: session-id }))
)

;; Admin functions
(define-public (set-rate (new-rate uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set rate-per-hour new-rate)
        (ok true)
    )
)

(define-public (set-duration-limits (min uint) (max uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (< min max) err-invalid-duration)
        (var-set min-duration min)
        (var-set max-duration max)
        (ok true)
    )
)

(define-public (initialize-spot (spot-id uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set parking-spots
            { spot-id: spot-id }
            { is-occupied: false, occupied-by: none }
        ))
    )
)

;; Public functions
(define-public (start-parking (spot-id uint) (duration uint))
    (let (
        (rate (var-get rate-per-hour))
        (cost (* rate duration))
        (current-time block-height)
        (end-time (+ current-time duration))
        (spot (unwrap! (map-get? parking-spots { spot-id: spot-id }) err-not-found))
        (existing-session (map-get? parking-sessions { user: tx-sender }))
    )
        (asserts! (>= duration (var-get min-duration)) err-invalid-duration)
        (asserts! (<= duration (var-get max-duration)) err-invalid-duration)
        (asserts! (not (get is-occupied spot)) err-already-active)
        (asserts! (is-none existing-session) err-already-active)
        
        (try! (stx-transfer? cost tx-sender (as-contract tx-sender)))
        
        (map-set parking-sessions
            { user: tx-sender }
            {
                spot-id: spot-id,
                start-time: current-time,
                end-time: end-time,
                paid-amount: cost,
                is-active: true
            }
        )
        
        (map-set parking-spots
            { spot-id: spot-id }
            { is-occupied: true, occupied-by: (some tx-sender) }
        )
        
        (var-set total-revenue (+ (var-get total-revenue) cost))
        (var-set total-sessions (+ (var-get total-sessions) u1))
        
        (ok { session-id: (var-get total-sessions), cost: cost, end-time: end-time })
    )
)

(define-public (end-parking)
    (let (
        (session (unwrap! (map-get? parking-sessions { user: tx-sender }) err-not-found))
        (spot-id (get spot-id session))
    )
        (asserts! (get is-active session) err-session-ended)
        
        (map-set parking-sessions
            { user: tx-sender }
            (merge session { is-active: false })
        )
        
        (map-set parking-spots
            { spot-id: spot-id }
            { is-occupied: false, occupied-by: none }
        )
        
        (ok true)
    )
)

(define-public (request-refund)
    (let (
        (session (unwrap! (map-get? parking-sessions { user: tx-sender }) err-not-found))
        (current-time block-height)
        (start-time (get start-time session))
        (end-time (get end-time session))
        (paid-amount (get paid-amount session))
        (is-active (get is-active session))
        (spot-id (get spot-id session))
        (session-id (var-get total-sessions))
    )
        (asserts! is-active err-session-ended)
        (asserts! (< current-time end-time) err-no-refund)
        
        (let (
            (time-used (- current-time start-time))
            (total-time (- end-time start-time))
            (time-remaining (- end-time current-time))
            (cost-per-block (/ paid-amount total-time))
            (used-cost (* cost-per-block time-used))
            (refund-amount (- paid-amount used-cost))
        )
            (asserts! (> refund-amount u0) err-no-refund)
            
            (try! (as-contract (stx-transfer? refund-amount tx-sender (unwrap-panic (get occupied-by (unwrap! (map-get? parking-spots { spot-id: spot-id }) err-not-found))))))
            
            (map-set parking-sessions
                { user: tx-sender }
                (merge session { is-active: false })
            )
            
            (map-set parking-spots
                { spot-id: spot-id }
                { is-occupied: false, occupied-by: none }
            )
            
            (map-set refund-history
                { user: tx-sender, session-id: session-id }
                {
                    refund-amount: refund-amount,
                    refund-time: current-time,
                    original-payment: paid-amount
                }
            )
            
            (var-set total-revenue (- (var-get total-revenue) refund-amount))
            
            (ok { refund-amount: refund-amount, time-used: time-used })
        )
    )
)

(define-public (extend-parking (additional-duration uint))
    (let (
        (session (unwrap! (map-get? parking-sessions { user: tx-sender }) err-not-found))
        (rate (var-get rate-per-hour))
        (additional-cost (* rate additional-duration))
        (current-end-time (get end-time session))
        (new-end-time (+ current-end-time additional-duration))
    )
        (asserts! (get is-active session) err-session-ended)
        (asserts! (>= additional-duration (var-get min-duration)) err-invalid-duration)
        
        (try! (stx-transfer? additional-cost tx-sender (as-contract tx-sender)))
        
        (map-set parking-sessions
            { user: tx-sender }
            (merge session {
                end-time: new-end-time,
                paid-amount: (+ (get paid-amount session) additional-cost)
            })
        )
        
        (var-set total-revenue (+ (var-get total-revenue) additional-cost))
        
        (ok { new-end-time: new-end-time, additional-cost: additional-cost })
    )
)

(define-public (withdraw-revenue (amount uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
        (ok true)
    )
)