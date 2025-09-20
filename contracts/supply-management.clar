;; Supply Management Contract for Relievix System
;; Manages inventory and distribution of relief supplies (food and water)

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u501))
(define-constant ERR-INSUFFICIENT-SUPPLY (err u502))
(define-constant ERR-INVALID-AMOUNT (err u503))
(define-constant ERR-SUPPLY-NOT-FOUND (err u504))
(define-constant ERR-SUPPLY-EXISTS (err u505))
(define-constant ERR-INVALID-SUPPLY-TYPE (err u506))
(define-constant ERR-EXPIRED-SUPPLY (err u507))
(define-constant ERR-INVALID-DISTRIBUTOR (err u508))

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; Supply types
(define-constant FOOD-SUPPLY u1)
(define-constant WATER-SUPPLY u2)

;; Supply managers (authorized to manage inventory)
(define-map supply-managers principal bool)

;; Supply distributors (authorized to distribute supplies)
(define-map supply-distributors principal bool)

;; Supply items registry
(define-map supply-items
  { supply-type: uint, item-id: uint }
  {
    name: (string-ascii 100),
    description: (string-ascii 200),
    quantity: uint,
    unit: (string-ascii 20),
    expiry-date: uint,
    added-by: principal,
    added-at: uint,
    last-updated: uint
  }
)

;; Supply distribution records
(define-map supply-distributions
  uint
  {
    supply-type: uint,
    item-id: uint,
    quantity: uint,
    recipient: principal,
    distributor: principal,
    distributed-at: uint,
    voucher-redemption-id: (optional uint)
  }
)

;; Supply replenishment records
(define-map supply-replenishments
  uint
  {
    supply-type: uint,
    item-id: uint,
    quantity: uint,
    supplier: principal,
    replenished-at: uint,
    batch-info: (string-ascii 100)
  }
)

;; Counters
(define-data-var item-counter uint u0)
(define-data-var distribution-counter uint u0)
(define-data-var replenishment-counter uint u0)

;; Supply statistics
(define-map supply-stats
  uint
  {
    total-added: uint,
    total-distributed: uint,
    current-stock: uint,
    active-items: uint
  }
)

;; Emergency supply thresholds
(define-map supply-thresholds
  uint
  {
    minimum-stock: uint,
    critical-stock: uint,
    alert-enabled: bool
  }
)

;; Initialize supply managers
(map-set supply-managers tx-sender true)
(map-set supply-distributors tx-sender true)

;; Initialize supply statistics
(map-set supply-stats FOOD-SUPPLY { total-added: u0, total-distributed: u0, current-stock: u0, active-items: u0 })
(map-set supply-stats WATER-SUPPLY { total-added: u0, total-distributed: u0, current-stock: u0, active-items: u0 })

;; Public Functions

;; Add supply manager (only contract owner)
(define-public (add-supply-manager (manager principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (ok (map-set supply-managers manager true))
  )
)

;; Add supply distributor (only supply managers)
(define-public (add-supply-distributor (distributor principal))
  (begin
    (asserts! (default-to false (map-get? supply-managers tx-sender)) ERR-NOT-AUTHORIZED)
    (ok (map-set supply-distributors distributor true))
  )
)

;; Add new supply item (only supply managers)
(define-public (add-supply-item 
    (supply-type uint) 
    (name (string-ascii 100)) 
    (description (string-ascii 200))
    (quantity uint)
    (unit (string-ascii 20))
    (expiry-in-days uint)
  )
  (let (
    (current-time burn-block-height)
    (item-id (+ (var-get item-counter) u1))
    (expiry-date (+ current-time expiry-in-days))
  )
    (asserts! (default-to false (map-get? supply-managers tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (> quantity u0) ERR-INVALID-AMOUNT)
    (asserts! (or (is-eq supply-type FOOD-SUPPLY) (is-eq supply-type WATER-SUPPLY)) ERR-INVALID-SUPPLY-TYPE)
    
    ;; Add supply item
    (map-set supply-items { supply-type: supply-type, item-id: item-id } {
      name: name,
      description: description,
      quantity: quantity,
      unit: unit,
      expiry-date: expiry-date,
      added-by: tx-sender,
      added-at: current-time,
      last-updated: current-time
    })
    
    ;; Update counters
    (var-set item-counter item-id)
    
    ;; Update statistics
    (let ((current-stats (unwrap! (map-get? supply-stats supply-type) ERR-INVALID-SUPPLY-TYPE)))
      (map-set supply-stats supply-type {
        total-added: (+ (get total-added current-stats) quantity),
        total-distributed: (get total-distributed current-stats),
        current-stock: (+ (get current-stock current-stats) quantity),
        active-items: (+ (get active-items current-stats) u1)
      })
    )
    
    (ok item-id)
  )
)

;; Replenish existing supply item (only supply managers)
(define-public (replenish-supply 
    (supply-type uint) 
    (item-id uint) 
    (additional-quantity uint)
    (batch-info (string-ascii 100))
  )
  (let (
    (current-time burn-block-height)
    (replenishment-id (+ (var-get replenishment-counter) u1))
    (supply-item (unwrap! (map-get? supply-items { supply-type: supply-type, item-id: item-id }) ERR-SUPPLY-NOT-FOUND))
  )
    (asserts! (default-to false (map-get? supply-managers tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (> additional-quantity u0) ERR-INVALID-AMOUNT)
    (asserts! (> (get expiry-date supply-item) current-time) ERR-EXPIRED-SUPPLY)
    
    ;; Record replenishment
    (map-set supply-replenishments replenishment-id {
      supply-type: supply-type,
      item-id: item-id,
      quantity: additional-quantity,
      supplier: tx-sender,
      replenished-at: current-time,
      batch-info: batch-info
    })
    
    ;; Update supply item quantity
    (map-set supply-items { supply-type: supply-type, item-id: item-id } {
      name: (get name supply-item),
      description: (get description supply-item),
      quantity: (+ (get quantity supply-item) additional-quantity),
      unit: (get unit supply-item),
      expiry-date: (get expiry-date supply-item),
      added-by: (get added-by supply-item),
      added-at: (get added-at supply-item),
      last-updated: current-time
    })
    
    ;; Update counters and statistics
    (var-set replenishment-counter replenishment-id)
    
    (let ((current-stats (unwrap! (map-get? supply-stats supply-type) ERR-INVALID-SUPPLY-TYPE)))
      (map-set supply-stats supply-type {
        total-added: (+ (get total-added current-stats) additional-quantity),
        total-distributed: (get total-distributed current-stats),
        current-stock: (+ (get current-stock current-stats) additional-quantity),
        active-items: (get active-items current-stats)
      })
    )
    
    (ok replenishment-id)
  )
)

;; Distribute supplies (only distributors)
(define-public (distribute-supply 
    (supply-type uint) 
    (item-id uint) 
    (quantity uint)
    (recipient principal)
    (voucher-redemption-id (optional uint))
  )
  (let (
    (current-time burn-block-height)
    (distribution-id (+ (var-get distribution-counter) u1))
    (supply-item (unwrap! (map-get? supply-items { supply-type: supply-type, item-id: item-id }) ERR-SUPPLY-NOT-FOUND))
  )
    (asserts! (default-to false (map-get? supply-distributors tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (> quantity u0) ERR-INVALID-AMOUNT)
    (asserts! (>= (get quantity supply-item) quantity) ERR-INSUFFICIENT-SUPPLY)
    (asserts! (> (get expiry-date supply-item) current-time) ERR-EXPIRED-SUPPLY)
    
    ;; Record distribution
    (map-set supply-distributions distribution-id {
      supply-type: supply-type,
      item-id: item-id,
      quantity: quantity,
      recipient: recipient,
      distributor: tx-sender,
      distributed-at: current-time,
      voucher-redemption-id: voucher-redemption-id
    })
    
    ;; Update supply item quantity
    (map-set supply-items { supply-type: supply-type, item-id: item-id } {
      name: (get name supply-item),
      description: (get description supply-item),
      quantity: (- (get quantity supply-item) quantity),
      unit: (get unit supply-item),
      expiry-date: (get expiry-date supply-item),
      added-by: (get added-by supply-item),
      added-at: (get added-at supply-item),
      last-updated: current-time
    })
    
    ;; Update counters and statistics
    (var-set distribution-counter distribution-id)
    
    (let ((current-stats (unwrap! (map-get? supply-stats supply-type) ERR-INVALID-SUPPLY-TYPE)))
      (map-set supply-stats supply-type {
        total-added: (get total-added current-stats),
        total-distributed: (+ (get total-distributed current-stats) quantity),
        current-stock: (- (get current-stock current-stats) quantity),
        active-items: (get active-items current-stats)
      })
    )
    
    (ok distribution-id)
  )
)

;; Set supply thresholds (only supply managers)
(define-public (set-supply-threshold 
    (supply-type uint) 
    (minimum-stock uint) 
    (critical-stock uint)
  )
  (begin
    (asserts! (default-to false (map-get? supply-managers tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (or (is-eq supply-type FOOD-SUPPLY) (is-eq supply-type WATER-SUPPLY)) ERR-INVALID-SUPPLY-TYPE)
    (asserts! (> minimum-stock critical-stock) ERR-INVALID-AMOUNT)
    
    (ok (map-set supply-thresholds supply-type {
      minimum-stock: minimum-stock,
      critical-stock: critical-stock,
      alert-enabled: true
    }))
  )
)

;; Read-only functions

;; Check if principal is supply manager
(define-read-only (is-supply-manager (manager principal))
  (default-to false (map-get? supply-managers manager))
)

;; Check if principal is supply distributor
(define-read-only (is-supply-distributor (distributor principal))
  (default-to false (map-get? supply-distributors distributor))
)

;; Get supply item details
(define-read-only (get-supply-item (supply-type uint) (item-id uint))
  (map-get? supply-items { supply-type: supply-type, item-id: item-id })
)

;; Get distribution details
(define-read-only (get-distribution (distribution-id uint))
  (map-get? supply-distributions distribution-id)
)

;; Get replenishment details
(define-read-only (get-replenishment (replenishment-id uint))
  (map-get? supply-replenishments replenishment-id)
)

;; Get supply statistics
(define-read-only (get-supply-stats (supply-type uint))
  (map-get? supply-stats supply-type)
)

;; Get supply thresholds
(define-read-only (get-supply-threshold (supply-type uint))
  (map-get? supply-thresholds supply-type)
)

;; Check if supply is running low
(define-read-only (is-supply-low (supply-type uint))
  (let (
    (stats (unwrap! (map-get? supply-stats supply-type) false))
    (threshold (map-get? supply-thresholds supply-type))
  )
    (match threshold
      some-threshold (< (get current-stock stats) (get minimum-stock some-threshold))
      false
    )
  )
)

;; Check if supply is critically low
(define-read-only (is-supply-critical (supply-type uint))
  (let (
    (stats (unwrap! (map-get? supply-stats supply-type) false))
    (threshold (map-get? supply-thresholds supply-type))
  )
    (match threshold
      some-threshold (< (get current-stock stats) (get critical-stock some-threshold))
      false
    )
  )
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (var-get contract-owner)
)
