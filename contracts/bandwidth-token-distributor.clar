;; title: bandwidth-token-distributor
;; version: 1.0.0
;; summary: Manages revenue distribution, subscriber billing, staking, and governance for decentralized ISP cooperative
;; description: Core contract for bandwidth token distribution, automated revenue splits, subscriber management, and staking-based governance

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-AMOUNT (err u101))
(define-constant ERR-INSUFFICIENT-BALANCE (err u102))
(define-constant ERR-SUBSCRIBER-NOT-FOUND (err u103))
(define-constant ERR-ALREADY-STAKED (err u104))
(define-constant ERR-NOT-STAKED (err u105))
(define-constant ERR-INVALID-PROPOSAL (err u106))
(define-constant ERR-ALREADY-VOTED (err u107))
(define-constant ERR-PROPOSAL-EXPIRED (err u108))
(define-constant ERR-INVALID-SUBSCRIBER (err u109))
(define-constant MIN-STAKE-AMOUNT u1000000)
(define-constant VOTING-PERIOD u144)
(define-constant REVENUE-POOL-PERCENTAGE u80)

;; Data Variables
(define-data-var total-staked uint u0)
(define-data-var total-revenue uint u0)
(define-data-var proposal-nonce uint u0)
(define-data-var total-subscribers uint u0)
(define-data-var revenue-pool uint u0)
(define-data-var last-distribution-block uint u0)

;; Data Maps
(define-map stakers principal {
  amount: uint,
  reward-debt: uint,
  joined-at: uint
})

(define-map subscribers principal {
  active: bool,
  subscription-amount: uint,
  last-payment: uint,
  total-paid: uint
})

(define-map revenue-shares principal uint)

(define-map governance-proposals uint {
  proposer: principal,
  description: (string-ascii 256),
  votes-for: uint,
  votes-against: uint,
  end-block: uint,
  executed: bool
})

(define-map proposal-votes {proposal-id: uint, voter: principal} bool)

;; Private Functions
(define-private (calculate-share (staker-amount uint) (total-staked-amount uint) (pool-amount uint))
  (if (is-eq total-staked-amount u0)
    u0
    (/ (* staker-amount pool-amount) total-staked-amount)
  )
)

(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

;; Read-Only Functions
(define-read-only (get-staker-info (staker principal))
  (map-get? stakers staker)
)

(define-read-only (get-subscriber-info (subscriber principal))
  (map-get? subscribers subscriber)
)

(define-read-only (get-total-staked)
  (var-get total-staked)
)

(define-read-only (get-total-revenue)
  (var-get total-revenue)
)

(define-read-only (get-revenue-pool)
  (var-get revenue-pool)
)

(define-read-only (get-total-subscribers)
  (var-get total-subscribers)
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? governance-proposals proposal-id)
)

(define-read-only (has-voted (proposal-id uint) (voter principal))
  (default-to false (map-get? proposal-votes {proposal-id: proposal-id, voter: voter}))
)

(define-read-only (calculate-claimable-rewards (staker principal))
  (let (
    (staker-data (unwrap! (map-get? stakers staker) u0))
    (staker-amount (get amount staker-data))
    (total-staked-amount (var-get total-staked))
    (pool (var-get revenue-pool))
  )
    (calculate-share staker-amount total-staked-amount pool)
  )
)

;; Public Functions
(define-public (stake-tokens (amount uint))
  (let (
    (staker tx-sender)
    (current-stake (default-to {amount: u0, reward-debt: u0, joined-at: u0} (map-get? stakers staker)))
  )
    (asserts! (>= amount MIN-STAKE-AMOUNT) ERR-INVALID-AMOUNT)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set stakers staker {
      amount: (+ (get amount current-stake) amount),
      reward-debt: (get reward-debt current-stake),
      joined-at: (if (is-eq (get amount current-stake) u0) stacks-block-height (get joined-at current-stake))
    })
    (var-set total-staked (+ (var-get total-staked) amount))
    (ok true)
  )
)

(define-public (unstake-tokens (amount uint))
  (let (
    (staker tx-sender)
    (staker-data (unwrap! (map-get? stakers staker) ERR-NOT-STAKED))
    (staked-amount (get amount staker-data))
  )
    (asserts! (>= staked-amount amount) ERR-INSUFFICIENT-BALANCE)
    (try! (as-contract (stx-transfer? amount tx-sender staker)))
    (if (is-eq staked-amount amount)
      (map-delete stakers staker)
      (map-set stakers staker {
        amount: (- staked-amount amount),
        reward-debt: (get reward-debt staker-data),
        joined-at: (get joined-at staker-data)
      })
    )
    (var-set total-staked (- (var-get total-staked) amount))
    (ok true)
  )
)

(define-public (add-subscriber (subscriber principal) (subscription-amount uint))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (> subscription-amount u0) ERR-INVALID-AMOUNT)
    (map-set subscribers subscriber {
      active: true,
      subscription-amount: subscription-amount,
      last-payment: stacks-block-height,
      total-paid: u0
    })
    (var-set total-subscribers (+ (var-get total-subscribers) u1))
    (ok true)
  )
)

(define-public (process-subscriber-payment (subscriber principal))
  (let (
    (subscriber-data (unwrap! (map-get? subscribers subscriber) ERR-SUBSCRIBER-NOT-FOUND))
    (payment-amount (get subscription-amount subscriber-data))
  )
    (asserts! (get active subscriber-data) ERR-INVALID-SUBSCRIBER)
    (try! (stx-transfer? payment-amount subscriber (as-contract tx-sender)))
    (let (
      (revenue-share (/ (* payment-amount REVENUE-POOL-PERCENTAGE) u100))
    )
      (var-set total-revenue (+ (var-get total-revenue) payment-amount))
      (var-set revenue-pool (+ (var-get revenue-pool) revenue-share))
      (map-set subscribers subscriber {
        active: (get active subscriber-data),
        subscription-amount: (get subscription-amount subscriber-data),
        last-payment: stacks-block-height,
        total-paid: (+ (get total-paid subscriber-data) payment-amount)
      })
      (ok true)
    )
  )
)

(define-public (claim-rewards)
  (let (
    (staker tx-sender)
    (staker-data (unwrap! (map-get? stakers staker) ERR-NOT-STAKED))
    (claimable (calculate-claimable-rewards staker))
  )
    (asserts! (> claimable u0) ERR-INVALID-AMOUNT)
    (try! (as-contract (stx-transfer? claimable tx-sender staker)))
    (var-set revenue-pool (- (var-get revenue-pool) claimable))
    (map-set stakers staker {
      amount: (get amount staker-data),
      reward-debt: (+ (get reward-debt staker-data) claimable),
      joined-at: (get joined-at staker-data)
    })
    (ok claimable)
  )
)

(define-public (create-proposal (description (string-ascii 256)))
  (let (
    (proposal-id (var-get proposal-nonce))
    (proposer tx-sender)
    (staker-data (unwrap! (map-get? stakers proposer) ERR-NOT-STAKED))
  )
    (asserts! (>= (get amount staker-data) MIN-STAKE-AMOUNT) ERR-NOT-AUTHORIZED)
    (map-set governance-proposals proposal-id {
      proposer: proposer,
      description: description,
      votes-for: u0,
      votes-against: u0,
      end-block: (+ stacks-block-height VOTING-PERIOD),
      executed: false
    })
    (var-set proposal-nonce (+ proposal-id u1))
    (ok proposal-id)
  )
)

(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
  (let (
    (voter tx-sender)
    (proposal (unwrap! (map-get? governance-proposals proposal-id) ERR-INVALID-PROPOSAL))
    (staker-data (unwrap! (map-get? stakers voter) ERR-NOT-STAKED))
    (voting-power (get amount staker-data))
  )
    (asserts! (< stacks-block-height (get end-block proposal)) ERR-PROPOSAL-EXPIRED)
    (asserts! (not (has-voted proposal-id voter)) ERR-ALREADY-VOTED)
    (map-set proposal-votes {proposal-id: proposal-id, voter: voter} true)
    (map-set governance-proposals proposal-id
      (if vote-for
        (merge proposal {votes-for: (+ (get votes-for proposal) voting-power)})
        (merge proposal {votes-against: (+ (get votes-against proposal) voting-power)})
      )
    )
    (ok true)
  )
)

(define-public (distribute-revenue)
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (var-set last-distribution-block stacks-block-height)
    (ok (var-get revenue-pool))
  )
)

