;; title: LoanLink
;; version: 1.0.0
;; summary: AMM pool for synthetic Bitcoin lending with collateralized debt positions
;; description: An AMM pool providing liquidity for synthetic Bitcoin lending protocols,
;;              enabling collateralized debt positions on Stacks.

;; traits
;;

;; token definitions
(define-fungible-token lp-token)
(define-fungible-token synth-btc)

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INSUFFICIENT-BALANCE (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-POOL-EMPTY (err u103))
(define-constant ERR-SLIPPAGE-TOO-HIGH (err u104))
(define-constant ERR-INSUFFICIENT-COLLATERAL (err u105))
(define-constant ERR-CDP-NOT-FOUND (err u106))
(define-constant ERR-CDP-HEALTHY (err u107))
(define-constant ERR-ZERO-LIQUIDITY (err u108))
(define-constant ERR-TRANSFER-FAILED (err u109))

;; Minimum collateralization ratio (150% = 15000 basis points)
(define-constant MIN-COLLATERAL-RATIO u15000)
;; Liquidation threshold (120% = 12000 basis points)
(define-constant LIQUIDATION-THRESHOLD u12000)
;; Protocol fee (0.3% = 30 basis points)
(define-constant PROTOCOL-FEE u30)
;; Basis points denominator
(define-constant BASIS-POINTS u10000)

;; data vars
(define-data-var pool-stx-balance uint u0)
(define-data-var pool-synth-btc-balance uint u0)
(define-data-var total-lp-supply uint u0)
(define-data-var btc-price uint u50000000000) ;; Price in micro-STX (50,000 STX per BTC)
(define-data-var pool-initialized bool false)
(define-data-var next-cdp-id uint u1)
(define-data-var total-protocol-fees uint u0)

;; data maps
(define-map liquidity-providers principal uint)

(define-map collateralized-debt-positions uint {
    owner: principal,
    collateral-amount: uint,
    debt-amount: uint,
    created-at: uint
})

(define-map user-cdps principal (list 10 uint))

;; private functions (must be defined before public functions that use them)

;; Integer square root using Newton's method with fold iteration
(define-private (sqrt-newton-step (i uint) (state {n: uint, x: uint}))
    (let (
        (n (get n state))
        (x (get x state))
        (x-new (/ (+ x (/ n x)) u2))
    )
        {n: n, x: (if (< x-new x) x-new x)}
    )
)

(define-private (calculate-sqrt (n uint))
    (if (<= n u1)
        n
        (let (
            (initial-guess (/ (+ n u1) u2))
            (result (fold sqrt-newton-step
                (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15)
                {n: n, x: initial-guess}))
        )
            (get x result)
        )
    )
)

;; public functions

;; Initialize the pool with initial liquidity
(define-public (initialize-pool (stx-amount uint) (synth-amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (not (var-get pool-initialized)) ERR-NOT-AUTHORIZED)
        (asserts! (> stx-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (> synth-amount u0) ERR-INVALID-AMOUNT)

        ;; Transfer STX to contract
        (try! (stx-transfer? stx-amount tx-sender (as-contract tx-sender)))

        ;; Mint initial synth-btc for the pool
        (try! (ft-mint? synth-btc synth-amount (as-contract tx-sender)))

        ;; Calculate initial LP tokens (geometric mean)
        (let ((lp-amount (calculate-sqrt (* stx-amount synth-amount))))
            (try! (ft-mint? lp-token lp-amount tx-sender))
            (var-set pool-stx-balance stx-amount)
            (var-set pool-synth-btc-balance synth-amount)
            (var-set total-lp-supply lp-amount)
            (var-set pool-initialized true)
            (map-set liquidity-providers tx-sender lp-amount)
            (ok lp-amount)
        )
    )
)

;; Add liquidity to the pool
(define-public (add-liquidity (stx-amount uint))
    (let (
        (current-stx (var-get pool-stx-balance))
        (current-synth (var-get pool-synth-btc-balance))
        (current-lp (var-get total-lp-supply))
    )
        (asserts! (var-get pool-initialized) ERR-POOL-EMPTY)
        (asserts! (> stx-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (> current-stx u0) ERR-POOL-EMPTY)

        (let (
            ;; Calculate proportional synth-btc needed
            (synth-needed (/ (* stx-amount current-synth) current-stx))
            ;; Calculate LP tokens to mint
            (lp-to-mint (/ (* stx-amount current-lp) current-stx))
        )
            (asserts! (> synth-needed u0) ERR-INVALID-AMOUNT)
            (asserts! (> lp-to-mint u0) ERR-INVALID-AMOUNT)

            ;; Transfer STX from user
            (try! (stx-transfer? stx-amount tx-sender (as-contract tx-sender)))

            ;; Mint synth-btc for pool (simulating deposit)
            (try! (ft-mint? synth-btc synth-needed (as-contract tx-sender)))

            ;; Mint LP tokens to user
            (try! (ft-mint? lp-token lp-to-mint tx-sender))

            ;; Update state
            (var-set pool-stx-balance (+ current-stx stx-amount))
            (var-set pool-synth-btc-balance (+ current-synth synth-needed))
            (var-set total-lp-supply (+ current-lp lp-to-mint))

            ;; Update user's LP balance
            (map-set liquidity-providers tx-sender
                (+ (default-to u0 (map-get? liquidity-providers tx-sender)) lp-to-mint))

            (ok {lp-tokens: lp-to-mint, synth-deposited: synth-needed})
        )
    )
)

;; Remove liquidity from the pool
(define-public (remove-liquidity (lp-amount uint))
    (let (
        (current-stx (var-get pool-stx-balance))
        (current-synth (var-get pool-synth-btc-balance))
        (current-lp (var-get total-lp-supply))
        (user-lp (default-to u0 (map-get? liquidity-providers tx-sender)))
    )
        (asserts! (> lp-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= user-lp lp-amount) ERR-INSUFFICIENT-BALANCE)
        (asserts! (> current-lp u0) ERR-POOL-EMPTY)

        (let (
            ;; Calculate proportional amounts to return
            (stx-to-return (/ (* lp-amount current-stx) current-lp))
            (synth-to-return (/ (* lp-amount current-synth) current-lp))
        )
            ;; Burn LP tokens
            (try! (ft-burn? lp-token lp-amount tx-sender))

            ;; Transfer STX back to user
            (try! (as-contract (stx-transfer? stx-to-return tx-sender tx-sender)))

            ;; Burn synth-btc from pool
            (try! (as-contract (ft-burn? synth-btc synth-to-return tx-sender)))

            ;; Update state
            (var-set pool-stx-balance (- current-stx stx-to-return))
            (var-set pool-synth-btc-balance (- current-synth synth-to-return))
            (var-set total-lp-supply (- current-lp lp-amount))

            ;; Update user's LP balance
            (map-set liquidity-providers tx-sender (- user-lp lp-amount))

            (ok {stx-returned: stx-to-return, synth-returned: synth-to-return})
        )
    )
)

;; Swap STX for synthetic BTC
(define-public (swap-stx-for-synth (stx-amount uint) (min-synth-out uint))
    (let (
        (current-stx (var-get pool-stx-balance))
        (current-synth (var-get pool-synth-btc-balance))
    )
        (asserts! (var-get pool-initialized) ERR-POOL-EMPTY)
        (asserts! (> stx-amount u0) ERR-INVALID-AMOUNT)

        (let (
            ;; Calculate output using constant product formula with fee
            (fee-amount (/ (* stx-amount PROTOCOL-FEE) BASIS-POINTS))
            (stx-after-fee (- stx-amount fee-amount))
            (synth-out (/ (* stx-after-fee current-synth) (+ current-stx stx-after-fee)))
        )
            (asserts! (>= synth-out min-synth-out) ERR-SLIPPAGE-TOO-HIGH)
            (asserts! (< synth-out current-synth) ERR-INSUFFICIENT-BALANCE)

            ;; Transfer STX from user
            (try! (stx-transfer? stx-amount tx-sender (as-contract tx-sender)))

            ;; Transfer synth-btc to user
            (try! (as-contract (ft-transfer? synth-btc synth-out tx-sender tx-sender)))

            ;; Update state
            (var-set pool-stx-balance (+ current-stx stx-amount))
            (var-set pool-synth-btc-balance (- current-synth synth-out))
            (var-set total-protocol-fees (+ (var-get total-protocol-fees) fee-amount))

            (ok {synth-received: synth-out, fee-paid: fee-amount})
        )
    )
)

;; Swap synthetic BTC for STX
(define-public (swap-synth-for-stx (synth-amount uint) (min-stx-out uint))
    (let (
        (current-stx (var-get pool-stx-balance))
        (current-synth (var-get pool-synth-btc-balance))
    )
        (asserts! (var-get pool-initialized) ERR-POOL-EMPTY)
        (asserts! (> synth-amount u0) ERR-INVALID-AMOUNT)

        (let (
            ;; Calculate output using constant product formula with fee
            (fee-amount (/ (* synth-amount PROTOCOL-FEE) BASIS-POINTS))
            (synth-after-fee (- synth-amount fee-amount))
            (stx-out (/ (* synth-after-fee current-stx) (+ current-synth synth-after-fee)))
        )
            (asserts! (>= stx-out min-stx-out) ERR-SLIPPAGE-TOO-HIGH)
            (asserts! (< stx-out current-stx) ERR-INSUFFICIENT-BALANCE)

            ;; Transfer synth-btc from user
            (try! (ft-transfer? synth-btc synth-amount tx-sender (as-contract tx-sender)))

            ;; Transfer STX to user
            (try! (as-contract (stx-transfer? stx-out tx-sender tx-sender)))

            ;; Update state
            (var-set pool-stx-balance (- current-stx stx-out))
            (var-set pool-synth-btc-balance (+ current-synth synth-amount))

            (ok {stx-received: stx-out, fee-paid: fee-amount})
        )
    )
)

;; Open a collateralized debt position
(define-public (open-cdp (collateral-amount uint) (debt-amount uint))
    (let (
        (cdp-id (var-get next-cdp-id))
        (collateral-value (* collateral-amount u1)) ;; 1:1 for STX
        (debt-value (/ (* debt-amount (var-get btc-price)) u1000000))
        (collateral-ratio (/ (* collateral-value BASIS-POINTS) debt-value))
    )
        (asserts! (> collateral-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (> debt-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= collateral-ratio MIN-COLLATERAL-RATIO) ERR-INSUFFICIENT-COLLATERAL)

        ;; Transfer collateral from user
        (try! (stx-transfer? collateral-amount tx-sender (as-contract tx-sender)))

        ;; Mint synthetic BTC to user
        (try! (ft-mint? synth-btc debt-amount tx-sender))

        ;; Create CDP
        (map-set collateralized-debt-positions cdp-id {
            owner: tx-sender,
            collateral-amount: collateral-amount,
            debt-amount: debt-amount,
            created-at: stacks-block-height
        })

        ;; Update user's CDP list
        (let ((current-cdps (default-to (list) (map-get? user-cdps tx-sender))))
            (map-set user-cdps tx-sender (unwrap! (as-max-len? (append current-cdps cdp-id) u10) ERR-NOT-AUTHORIZED))
        )

        (var-set next-cdp-id (+ cdp-id u1))

        (ok {cdp-id: cdp-id, collateral-ratio: collateral-ratio})
    )
)

;; Close a CDP by repaying debt
(define-public (close-cdp (cdp-id uint))
    (let (
        (cdp (unwrap! (map-get? collateralized-debt-positions cdp-id) ERR-CDP-NOT-FOUND))
    )
        (asserts! (is-eq (get owner cdp) tx-sender) ERR-NOT-AUTHORIZED)

        ;; Burn the debt amount of synth-btc
        (try! (ft-burn? synth-btc (get debt-amount cdp) tx-sender))

        ;; Return collateral to user
        (try! (as-contract (stx-transfer? (get collateral-amount cdp) tx-sender tx-sender)))

        ;; Remove CDP
        (map-delete collateralized-debt-positions cdp-id)

        (ok {collateral-returned: (get collateral-amount cdp)})
    )
)

;; Add collateral to existing CDP
(define-public (add-collateral (cdp-id uint) (amount uint))
    (let (
        (cdp (unwrap! (map-get? collateralized-debt-positions cdp-id) ERR-CDP-NOT-FOUND))
    )
        (asserts! (is-eq (get owner cdp) tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)

        ;; Transfer additional collateral
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Update CDP
        (map-set collateralized-debt-positions cdp-id
            (merge cdp {collateral-amount: (+ (get collateral-amount cdp) amount)}))

        (ok {new-collateral: (+ (get collateral-amount cdp) amount)})
    )
)

;; Repay part of CDP debt
(define-public (repay-debt (cdp-id uint) (amount uint))
    (let (
        (cdp (unwrap! (map-get? collateralized-debt-positions cdp-id) ERR-CDP-NOT-FOUND))
    )
        (asserts! (is-eq (get owner cdp) tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (<= amount (get debt-amount cdp)) ERR-INVALID-AMOUNT)

        ;; Burn synth-btc
        (try! (ft-burn? synth-btc amount tx-sender))

        ;; Update CDP
        (map-set collateralized-debt-positions cdp-id
            (merge cdp {debt-amount: (- (get debt-amount cdp) amount)}))

        (ok {remaining-debt: (- (get debt-amount cdp) amount)})
    )
)

;; Liquidate an undercollateralized CDP
(define-public (liquidate-cdp (cdp-id uint))
    (let (
        (cdp (unwrap! (map-get? collateralized-debt-positions cdp-id) ERR-CDP-NOT-FOUND))
        (collateral-value (get collateral-amount cdp))
        (debt-value (/ (* (get debt-amount cdp) (var-get btc-price)) u1000000))
        (collateral-ratio (/ (* collateral-value BASIS-POINTS) debt-value))
    )
        ;; Check if CDP is undercollateralized
        (asserts! (< collateral-ratio LIQUIDATION-THRESHOLD) ERR-CDP-HEALTHY)

        ;; Liquidator pays the debt
        (try! (ft-burn? synth-btc (get debt-amount cdp) tx-sender))

        ;; Liquidator receives the collateral (with potential bonus)
        (try! (as-contract (stx-transfer? (get collateral-amount cdp) tx-sender tx-sender)))

        ;; Remove CDP
        (map-delete collateralized-debt-positions cdp-id)

        (ok {collateral-seized: (get collateral-amount cdp), debt-covered: (get debt-amount cdp)})
    )
)

;; Update BTC price (oracle simulation - in production would use actual oracle)
(define-public (update-btc-price (new-price uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (> new-price u0) ERR-INVALID-AMOUNT)
        (var-set btc-price new-price)
        (ok new-price)
    )
)

;; Withdraw protocol fees (owner only)
(define-public (withdraw-fees)
    (let ((fees (var-get total-protocol-fees)))
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (> fees u0) ERR-INVALID-AMOUNT)

        (try! (as-contract (stx-transfer? fees tx-sender CONTRACT-OWNER)))
        (var-set total-protocol-fees u0)

        (ok fees)
    )
)

;; read only functions

;; Get pool information
(define-read-only (get-pool-info)
    {
        stx-balance: (var-get pool-stx-balance),
        synth-btc-balance: (var-get pool-synth-btc-balance),
        total-lp-supply: (var-get total-lp-supply),
        initialized: (var-get pool-initialized),
        btc-price: (var-get btc-price),
        protocol-fees: (var-get total-protocol-fees)
    }
)

;; Get user's LP balance
(define-read-only (get-lp-balance (user principal))
    (default-to u0 (map-get? liquidity-providers user))
)

;; Get CDP information
(define-read-only (get-cdp (cdp-id uint))
    (map-get? collateralized-debt-positions cdp-id)
)

;; Get user's CDPs
(define-read-only (get-user-cdps (user principal))
    (default-to (list) (map-get? user-cdps user))
)

;; Calculate collateral ratio for a CDP
(define-read-only (get-cdp-health (cdp-id uint))
    (match (map-get? collateralized-debt-positions cdp-id)
        cdp (let (
            (collateral-value (get collateral-amount cdp))
            (debt-value (/ (* (get debt-amount cdp) (var-get btc-price)) u1000000))
            (collateral-ratio (if (> debt-value u0)
                (/ (* collateral-value BASIS-POINTS) debt-value)
                u0))
        )
            (ok {
                collateral-ratio: collateral-ratio,
                is-healthy: (>= collateral-ratio LIQUIDATION-THRESHOLD),
                can-be-liquidated: (< collateral-ratio LIQUIDATION-THRESHOLD)
            })
        )
        ERR-CDP-NOT-FOUND
    )
)

;; Calculate expected output for STX to synth swap
(define-read-only (get-stx-to-synth-quote (stx-amount uint))
    (let (
        (current-stx (var-get pool-stx-balance))
        (current-synth (var-get pool-synth-btc-balance))
        (fee-amount (/ (* stx-amount PROTOCOL-FEE) BASIS-POINTS))
        (stx-after-fee (- stx-amount fee-amount))
    )
        (if (> current-stx u0)
            (ok (/ (* stx-after-fee current-synth) (+ current-stx stx-after-fee)))
            ERR-POOL-EMPTY
        )
    )
)

;; Calculate expected output for synth to STX swap
(define-read-only (get-synth-to-stx-quote (synth-amount uint))
    (let (
        (current-stx (var-get pool-stx-balance))
        (current-synth (var-get pool-synth-btc-balance))
        (fee-amount (/ (* synth-amount PROTOCOL-FEE) BASIS-POINTS))
        (synth-after-fee (- synth-amount fee-amount))
    )
        (if (> current-synth u0)
            (ok (/ (* synth-after-fee current-stx) (+ current-synth synth-after-fee)))
            ERR-POOL-EMPTY
        )
    )
)

;; Calculate required collateral for desired debt
(define-read-only (calculate-required-collateral (debt-amount uint))
    (let (
        (debt-value (/ (* debt-amount (var-get btc-price)) u1000000))
        (min-collateral (/ (* debt-value MIN-COLLATERAL-RATIO) BASIS-POINTS))
    )
        min-collateral
    )
)

