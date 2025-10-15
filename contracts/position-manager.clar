;; Derivex Position Manager Contract
;; Manages user positions, collateral, liquidations, and risk management

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-insufficient-collateral (err u202))
(define-constant err-position-not-liquidatable (err u203))
(define-constant err-invalid-params (err u204))
(define-constant err-unauthorized (err u205))
(define-constant err-insufficient-funds (err u207))

;; Risk management constants
(define-constant min-collateral-ratio u12000) ;; 120% minimum ratio
(define-constant liquidation-threshold u11000) ;; 110% liquidation threshold
(define-constant liquidation-penalty u500) ;; 5% liquidation penalty
(define-constant max-leverage u1000) ;; 10x maximum leverage

;; Data Variables
(define-data-var next-position-id uint u1)
(define-data-var liquidation-reward-rate uint u200) ;; 2% reward for liquidators
(define-data-var total-collateral uint u0)
(define-data-var insurance-fund uint u0)

;; Data Maps

;; User positions with detailed tracking
(define-map user-positions uint {
    owner: principal,
    contract-id: uint,
    contract-type: (string-ascii 10),
    size: uint,
    collateral: uint,
    entry-price: uint,
    is-long: bool,
    leverage: uint,
    opened-at: uint,
    last-updated: uint,
    is-active: bool
})

;; User position IDs for easier lookup
(define-map user-position-ids {owner: principal, index: uint} uint)

;; Position counts per user
(define-map user-position-count principal uint)

;; Collateral deposits per user
(define-map user-collateral-balance principal uint)

;; Risk metrics per asset
(define-map asset-risk-metrics (string-ascii 10) {
    volatility: uint,
    max-position-size: uint,
    margin-requirement: uint
})

;; Position profit/loss tracking
(define-map position-pnl uint {
    unrealized-pnl: int,
    realized-pnl: int,
    last-mark-price: uint,
    last-calculated: uint
})

;; Liquidation history for analytics
(define-map liquidation-history uint {
    position-id: uint,
    liquidator: principal,
    liquidated-at: uint,
    collateral-seized: uint,
    penalty-paid: uint
})

;; Read-only functions

(define-read-only (get-position (position-id uint))
    (map-get? user-positions position-id))

(define-read-only (get-user-position-count (owner principal))
    (default-to u0 (map-get? user-position-count owner)))

(define-read-only (get-user-position-id (owner principal) (index uint))
    (map-get? user-position-ids {owner: owner, index: index}))

(define-read-only (get-collateral-balance (user principal))
    (default-to u0 (map-get? user-collateral-balance user)))

(define-read-only (get-position-pnl (position-id uint))
    (map-get? position-pnl position-id))

(define-read-only (get-asset-risk-metrics (asset (string-ascii 10)))
    (map-get? asset-risk-metrics asset))

(define-read-only (get-total-collateral)
    (var-get total-collateral))

(define-read-only (get-insurance-fund)
    (var-get insurance-fund))

;; Calculate collateral ratio for a position
(define-read-only (calculate-collateral-ratio (position-id uint) (current-price uint))
    (match (get-position position-id)
        position 
            (let (
                (collateral (get collateral position))
                (size (get size position))
                (position-value (* size current-price))
            )
                (if (> position-value u0)
                    (ok (/ (* collateral u10000) position-value))
                    (err err-invalid-params)))
        (err err-not-found)))

;; Check if position is liquidatable
(define-read-only (is-position-liquidatable (position-id uint) (current-price uint))
    (match (calculate-collateral-ratio position-id current-price)
        ratio (ok (< ratio liquidation-threshold))
        error (err error)))

;; Calculate maximum position size based on collateral
(define-read-only (calculate-max-position-size (collateral uint) (price uint) (leverage uint))
    (let (
        (max-value (* collateral leverage))
    )
        (/ max-value price)))

;; Private functions

(define-private (update-total-collateral (amount int))
    (let (
        (current-total (var-get total-collateral))
        (new-total (if (>= amount 0)
                       (+ current-total (to-uint amount))
                       (if (>= current-total (to-uint (- amount)))
                           (- current-total (to-uint (- amount)))
                           u0)))
    )
        (var-set total-collateral new-total)))

(define-private (calculate-liquidation-penalty (collateral uint))
    (/ (* collateral liquidation-penalty) u10000))

;; Public functions

;; Admin functions
(define-public (set-risk-parameters 
    (new-min-ratio uint)
    (new-liquidation-threshold uint)
    (new-liquidation-reward uint)
)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> new-min-ratio new-liquidation-threshold) err-invalid-params)
        (asserts! (< new-liquidation-reward u1000) err-invalid-params)
        
        (var-set liquidation-reward-rate new-liquidation-reward)
        (ok true)))

(define-public (set-asset-risk-metrics
    (asset (string-ascii 10))
    (volatility uint)
    (max-size uint)
    (margin-req uint)
)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> volatility u0) err-invalid-params)
        (asserts! (> max-size u0) err-invalid-params)
        
        (ok (map-set asset-risk-metrics asset {
            volatility: volatility,
            max-position-size: max-size,
            margin-requirement: margin-req
        }))))

;; Deposit collateral
(define-public (deposit-collateral (amount uint))
    (begin
        (asserts! (> amount u0) err-invalid-params)
        
        ;; Transfer STX from user
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        ;; Update user collateral balance
        (let (
            (current-balance (get-collateral-balance tx-sender))
            (new-balance (+ current-balance amount))
        )
            (map-set user-collateral-balance tx-sender new-balance)
            (update-total-collateral (to-int amount))
            (ok new-balance))))

;; Withdraw collateral
(define-public (withdraw-collateral (amount uint))
    (let (
        (current-balance (get-collateral-balance tx-sender))
        (position-count (get-user-position-count tx-sender))
    )
        (asserts! (> amount u0) err-invalid-params)
        (asserts! (>= current-balance amount) err-insufficient-funds)
        (asserts! (is-eq position-count u0) err-invalid-params)
        
        ;; Update balance and transfer
        (let (
            (new-balance (- current-balance amount))
        )
            (map-set user-collateral-balance tx-sender new-balance)
            (update-total-collateral (to-int (- amount)))
            (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
            (ok new-balance))))

;; Open a new position
(define-public (open-position
    (contract-id uint)
    (contract-type (string-ascii 10))
    (size uint)
    (collateral-amount uint)
    (entry-price uint)
    (is-long bool)
    (leverage uint)
)
    (let (
        (position-id (var-get next-position-id))
        (user-balance (get-collateral-balance tx-sender))
        (user-pos-count (get-user-position-count tx-sender))
    )
        (asserts! (> size u0) err-invalid-params)
        (asserts! (> collateral-amount u0) err-invalid-params)
        (asserts! (> entry-price u0) err-invalid-params)
        (asserts! (<= leverage max-leverage) err-invalid-params)
        (asserts! (>= user-balance collateral-amount) err-insufficient-collateral)
        
        ;; Check if position size is within limits
        (let (
            (max-size (calculate-max-position-size collateral-amount entry-price leverage))
        )
            (asserts! (<= size max-size) err-invalid-params)
            
            ;; Create position
            (map-set user-positions position-id {
                owner: tx-sender,
                contract-id: contract-id,
                contract-type: contract-type,
                size: size,
                collateral: collateral-amount,
                entry-price: entry-price,
                is-long: is-long,
                leverage: leverage,
                opened-at: stacks-block-height,
                last-updated: stacks-block-height,
                is-active: true
            })
            
            ;; Update user mappings
            (map-set user-position-ids {owner: tx-sender, index: user-pos-count} position-id)
            (map-set user-position-count tx-sender (+ user-pos-count u1))
            
            ;; Update collateral balance
            (map-set user-collateral-balance tx-sender (- user-balance collateral-amount))
            
            ;; Initialize P&L tracking
            (map-set position-pnl position-id {
                unrealized-pnl: 0,
                realized-pnl: 0,
                last-mark-price: entry-price,
                last-calculated: stacks-block-height
            })
            
            (var-set next-position-id (+ position-id u1))
            (ok position-id))))

;; Close position
(define-public (close-position (position-id uint) (exit-price uint))
    (let (
        (position (unwrap! (get-position position-id) err-not-found))
    )
        (asserts! (is-eq (get owner position) tx-sender) err-unauthorized)
        (asserts! (get is-active position) err-not-found)
        (asserts! (> exit-price u0) err-invalid-params)
        
        (let (
            (size (get size position))
            (entry-price (get entry-price position))
            (is-long (get is-long position))
            (collateral (get collateral position))
            (has-profit (if is-long
                           (> exit-price entry-price)
                           (> entry-price exit-price)))
            (pnl-amount (if has-profit
                           (if is-long
                               (* size (- exit-price entry-price))
                               (* size (- entry-price exit-price)))
                           (if is-long
                               (* size (- entry-price exit-price))
                               (* size (- exit-price entry-price)))))
            (final-value (if has-profit
                            (+ collateral pnl-amount)
                            (if (> collateral pnl-amount)
                                (- collateral pnl-amount)
                                u0)))
        )
            ;; Mark position as inactive
            (map-set user-positions position-id
                (merge position {is-active: false, last-updated: stacks-block-height}))
            
            ;; Return collateral + P&L to user
            (if (> final-value u0)
                (let (
                    (current-balance (get-collateral-balance tx-sender))
                )
                    (map-set user-collateral-balance tx-sender (+ current-balance final-value))
                    (ok final-value))
                (ok u0)))))

;; Add collateral to existing position
(define-public (add-collateral (position-id uint) (additional-collateral uint))
    (let (
        (position (unwrap! (get-position position-id) err-not-found))
        (user-balance (get-collateral-balance tx-sender))
    )
        (asserts! (is-eq (get owner position) tx-sender) err-unauthorized)
        (asserts! (get is-active position) err-not-found)
        (asserts! (> additional-collateral u0) err-invalid-params)
        (asserts! (>= user-balance additional-collateral) err-insufficient-collateral)
        
        ;; Update position collateral
        (let (
            (new-collateral (+ (get collateral position) additional-collateral))
        )
            (map-set user-positions position-id
                (merge position {
                    collateral: new-collateral,
                    last-updated: stacks-block-height
                }))
            
            ;; Update user balance
            (map-set user-collateral-balance tx-sender (- user-balance additional-collateral))
            (ok new-collateral))))

;; Liquidate under-collateralized position
(define-public (liquidate-position (position-id uint) (current-price uint))
    (let (
        (position (unwrap! (get-position position-id) err-not-found))
        (is-liquidatable (unwrap! (is-position-liquidatable position-id current-price) err-insufficient-collateral))
    )
        (asserts! (get is-active position) err-not-found)
        (asserts! is-liquidatable err-position-not-liquidatable)
        
        (let (
            (collateral (get collateral position))
            (penalty (calculate-liquidation-penalty collateral))
            (liquidator-reward (/ (* collateral (var-get liquidation-reward-rate)) u10000))
            (remaining-collateral (if (> collateral (+ penalty liquidator-reward))
                                     (- collateral (+ penalty liquidator-reward))
                                     u0))
        )
            ;; Mark position as liquidated
            (map-set user-positions position-id
                (merge position {is-active: false, last-updated: stacks-block-height}))
            
            ;; Reward to liquidator
            (if (> liquidator-reward u0)
                (try! (as-contract (stx-transfer? liquidator-reward tx-sender tx-sender)))
                true)
            
            ;; Penalty to insurance fund
            (var-set insurance-fund (+ (var-get insurance-fund) penalty))
            
            ;; Remaining to position owner
            (if (> remaining-collateral u0)
                (let (
                    (owner (get owner position))
                    (owner-balance (get-collateral-balance owner))
                )
                    (map-set user-collateral-balance owner (+ owner-balance remaining-collateral))
                    (ok position-id))
                (ok position-id)))))