;; title: network-infrastructure
;; version: 1.0.0
;; summary: Manages physical network nodes, bandwidth allocation, and infrastructure monitoring
;; description: Handles registration and management of network infrastructure, bandwidth tracking, and node performance metrics

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-INVALID-NODE (err u201))
(define-constant ERR-NODE-EXISTS (err u202))
(define-constant ERR-NODE-NOT-FOUND (err u203))
(define-constant ERR-INVALID-BANDWIDTH (err u204))
(define-constant ERR-INSUFFICIENT-CAPACITY (err u205))
(define-constant ERR-NODE-INACTIVE (err u206))
(define-constant ERR-INVALID-STATUS (err u207))
(define-constant ERR-MAINTENANCE-REQUIRED (err u208))
(define-constant MIN-BANDWIDTH-CAPACITY u100)
(define-constant MAX-NODES-PER-OPERATOR u10)
(define-constant MAINTENANCE-THRESHOLD u90)
(define-constant PERFORMANCE-THRESHOLD u70)

;; Data Variables
(define-data-var total-nodes uint u0)
(define-data-var total-bandwidth-capacity uint u0)
(define-data-var total-bandwidth-allocated uint u0)
(define-data-var active-nodes uint u0)
(define-data-var network-health-score uint u100)

;; Data Maps
(define-map network-nodes uint {
  operator: principal,
  location: (string-ascii 64),
  bandwidth-capacity: uint,
  bandwidth-allocated: uint,
  active: bool,
  uptime-percentage: uint,
  last-maintenance: uint,
  registered-at: uint,
  total-data-served: uint
})

(define-map node-operators principal {
  total-nodes: uint,
  reputation-score: uint,
  total-uptime: uint,
  violations: uint
})

(define-map bandwidth-allocations {node-id: uint, subscriber: principal} {
  allocated-bandwidth: uint,
  usage: uint,
  allocated-at: uint
})

(define-map node-performance-logs {node-id: uint, timestamp: uint} {
  uptime: uint,
  data-served: uint,
  errors: uint,
  response-time: uint
})

(define-map operator-node-ids {operator: principal, index: uint} uint)

;; Private Functions
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (calculate-utilization (allocated uint) (capacity uint))
  (if (is-eq capacity u0)
    u0
    (/ (* allocated u100) capacity)
  )
)

(define-private (update-network-health)
  (let (
    (total (var-get total-nodes))
    (active (var-get active-nodes))
    (health-score (if (is-eq total u0)
                    u100
                    (/ (* active u100) total)))
  )
    (var-set network-health-score health-score)
    health-score
  )
)

;; Read-Only Functions
(define-read-only (get-node-info (node-id uint))
  (map-get? network-nodes node-id)
)

(define-read-only (get-operator-info (operator principal))
  (map-get? node-operators operator)
)

(define-read-only (get-total-nodes)
  (var-get total-nodes)
)

(define-read-only (get-active-nodes)
  (var-get active-nodes)
)

(define-read-only (get-total-bandwidth-capacity)
  (var-get total-bandwidth-capacity)
)

(define-read-only (get-total-bandwidth-allocated)
  (var-get total-bandwidth-allocated)
)

(define-read-only (get-network-health-score)
  (var-get network-health-score)
)

(define-read-only (get-bandwidth-allocation (node-id uint) (subscriber principal))
  (map-get? bandwidth-allocations {node-id: node-id, subscriber: subscriber})
)

(define-read-only (get-node-utilization (node-id uint))
  (let (
    (node-data (unwrap! (map-get? network-nodes node-id) u0))
  )
    (calculate-utilization (get bandwidth-allocated node-data) (get bandwidth-capacity node-data))
  )
)

(define-read-only (get-available-bandwidth (node-id uint))
  (let (
    (node-data (unwrap! (map-get? network-nodes node-id) u0))
  )
    (- (get bandwidth-capacity node-data) (get bandwidth-allocated node-data))
  )
)

(define-read-only (get-performance-log (node-id uint) (timestamp uint))
  (map-get? node-performance-logs {node-id: node-id, timestamp: timestamp})
)

;; Public Functions
(define-public (register-node (location (string-ascii 64)) (bandwidth-capacity uint))
  (let (
    (operator tx-sender)
    (node-id (var-get total-nodes))
    (operator-data (default-to {total-nodes: u0, reputation-score: u100, total-uptime: u0, violations: u0} 
                                (map-get? node-operators operator)))
  )
    (asserts! (>= bandwidth-capacity MIN-BANDWIDTH-CAPACITY) ERR-INVALID-BANDWIDTH)
    (asserts! (< (get total-nodes operator-data) MAX-NODES-PER-OPERATOR) ERR-NOT-AUTHORIZED)
    (map-set network-nodes node-id {
      operator: operator,
      location: location,
      bandwidth-capacity: bandwidth-capacity,
      bandwidth-allocated: u0,
      active: true,
      uptime-percentage: u100,
      last-maintenance: stacks-block-height,
      registered-at: stacks-block-height,
      total-data-served: u0
    })
    (map-set node-operators operator {
      total-nodes: (+ (get total-nodes operator-data) u1),
      reputation-score: (get reputation-score operator-data),
      total-uptime: (get total-uptime operator-data),
      violations: (get violations operator-data)
    })
    (map-set operator-node-ids {operator: operator, index: (get total-nodes operator-data)} node-id)
    (var-set total-nodes (+ node-id u1))
    (var-set total-bandwidth-capacity (+ (var-get total-bandwidth-capacity) bandwidth-capacity))
    (var-set active-nodes (+ (var-get active-nodes) u1))
    (ok node-id)
  )
)

(define-public (allocate-bandwidth (node-id uint) (subscriber principal) (bandwidth uint))
  (let (
    (node-data (unwrap! (map-get? network-nodes node-id) ERR-NODE-NOT-FOUND))
    (available (- (get bandwidth-capacity node-data) (get bandwidth-allocated node-data)))
  )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (get active node-data) ERR-NODE-INACTIVE)
    (asserts! (>= available bandwidth) ERR-INSUFFICIENT-CAPACITY)
    (map-set bandwidth-allocations {node-id: node-id, subscriber: subscriber} {
      allocated-bandwidth: bandwidth,
      usage: u0,
      allocated-at: stacks-block-height
    })
    (map-set network-nodes node-id
      (merge node-data {bandwidth-allocated: (+ (get bandwidth-allocated node-data) bandwidth)})
    )
    (var-set total-bandwidth-allocated (+ (var-get total-bandwidth-allocated) bandwidth))
    (ok true)
  )
)

(define-public (deallocate-bandwidth (node-id uint) (subscriber principal))
  (let (
    (node-data (unwrap! (map-get? network-nodes node-id) ERR-NODE-NOT-FOUND))
    (allocation (unwrap! (map-get? bandwidth-allocations {node-id: node-id, subscriber: subscriber}) ERR-INVALID-BANDWIDTH))
    (bandwidth (get allocated-bandwidth allocation))
  )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (map-delete bandwidth-allocations {node-id: node-id, subscriber: subscriber})
    (map-set network-nodes node-id
      (merge node-data {bandwidth-allocated: (- (get bandwidth-allocated node-data) bandwidth)})
    )
    (var-set total-bandwidth-allocated (- (var-get total-bandwidth-allocated) bandwidth))
    (ok true)
  )
)

(define-public (update-node-status (node-id uint) (active bool))
  (let (
    (node-data (unwrap! (map-get? network-nodes node-id) ERR-NODE-NOT-FOUND))
  )
    (asserts! (or (is-contract-owner) (is-eq tx-sender (get operator node-data))) ERR-NOT-AUTHORIZED)
    (map-set network-nodes node-id (merge node-data {active: active}))
    (if active
      (var-set active-nodes (+ (var-get active-nodes) u1))
      (var-set active-nodes (- (var-get active-nodes) u1))
    )
    (update-network-health)
    (ok true)
  )
)

(define-public (record-performance (node-id uint) (uptime uint) (data-served uint) (errors uint) (response-time uint))
  (let (
    (node-data (unwrap! (map-get? network-nodes node-id) ERR-NODE-NOT-FOUND))
  )
    (asserts! (or (is-contract-owner) (is-eq tx-sender (get operator node-data))) ERR-NOT-AUTHORIZED)
    (map-set node-performance-logs {node-id: node-id, timestamp: stacks-block-height} {
      uptime: uptime,
      data-served: data-served,
      errors: errors,
      response-time: response-time
    })
    (map-set network-nodes node-id
      (merge node-data {
        uptime-percentage: uptime,
        total-data-served: (+ (get total-data-served node-data) data-served)
      })
    )
    (ok true)
  )
)

(define-public (perform-maintenance (node-id uint))
  (let (
    (node-data (unwrap! (map-get? network-nodes node-id) ERR-NODE-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (get operator node-data)) ERR-NOT-AUTHORIZED)
    (map-set network-nodes node-id (merge node-data {last-maintenance: stacks-block-height}))
    (ok true)
  )
)

(define-public (update-operator-reputation (operator principal) (score uint))
  (let (
    (operator-data (unwrap! (map-get? node-operators operator) ERR-NOT-AUTHORIZED))
  )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (<= score u100) ERR-INVALID-STATUS)
    (map-set node-operators operator
      (merge operator-data {reputation-score: score})
    )
    (ok true)
  )
)

