;; Relief Voucher Contract for Relievix System
;; Manages tokenized relief vouchers for food and water distribution

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u401))
(define-constant ERR-INSUFFICIENT-BALANCE (err u402))
(define-constant ERR-INVALID-AMOUNT (err u403))
(define-constant ERR-ALREADY-ADMIN (err u404))
(define-constant ERR-NOT-ADMIN (err u405))
(define-constant ERR-BENEFICIARY-EXISTS (err u406))
(define-constant ERR-BENEFICIARY-NOT-FOUND (err u407))
(define-constant ERR-INVALID-VOUCHER-TYPE (err u408))
(define-constant ERR-VOUCHER-EXPIRED (err u409))

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; Voucher types
(define-constant FOOD-VOUCHER u1)
(define-constant WATER-VOUCHER u2)

;; Administrator management
(define-map administrators principal bool)

;; Beneficiary registration
(define-map beneficiaries 
  principal 
  {
    name: (string-ascii 100),
    registered-at: uint,
    verified: bool
  }
)

;; Voucher balances for each beneficiary by type
(define-map voucher-balances 
  { beneficiary: principal, voucher-type: uint }
  { balance: uint, last-updated: uint }
)

;; Voucher issuance records
(define-map voucher-issuances
  uint
  {
    beneficiary: principal,
    voucher-type: uint,
    amount: uint,
    issued-by: principal,
    issued-at: uint,
    expires-at: uint
  }
)

;; Voucher redemption records
(define-map voucher-redemptions
  uint
  {
    beneficiary: principal,
    voucher-type: uint,
    amount: uint,
    redeemed-at: uint,
    item-received: (string-ascii 50)
  }
)

;; Counters
(define-data-var issuance-counter uint u0)
(define-data-var redemption-counter uint u0)
(define-data-var total-vouchers-issued uint u0)
(define-data-var total-vouchers-redeemed uint u0)

;; Statistics tracking
(define-map voucher-stats
  uint
  {
    total-issued: uint,
    total-redeemed: uint,
    active-vouchers: uint
  }
)

;; Initialize administrator
(map-set administrators tx-sender true)

;; Public Functions

;; Add new administrator (only contract owner)
(define-public (add-administrator (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (not (default-to false (map-get? administrators new-admin))) ERR-ALREADY-ADMIN)
    (ok (map-set administrators new-admin true))
  )
)

;; Remove administrator (only contract owner)
(define-public (remove-administrator (admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq admin (var-get contract-owner))) ERR-NOT-AUTHORIZED)
    (ok (map-delete administrators admin))
  )
)

;; Register new beneficiary (only administrators)
(define-public (register-beneficiary (beneficiary principal) (name (string-ascii 100)))
  (let ((current-time burn-block-height))
    (asserts! (default-to false (map-get? administrators tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (is-none (map-get? beneficiaries beneficiary)) ERR-BENEFICIARY-EXISTS)
    (ok (map-set beneficiaries beneficiary {
      name: name,
      registered-at: current-time,
      verified: true
    }))
  )
)

;; Issue vouchers to beneficiary (only administrators)
(define-public (issue-vouchers (beneficiary principal) (voucher-type uint) (amount uint) (expires-in-blocks uint))
  (let (
    (current-time burn-block-height)
    (issuance-id (+ (var-get issuance-counter) u1))
    (expires-at (+ current-time expires-in-blocks))
    (current-balance (default-to { balance: u0, last-updated: current-time } 
                       (map-get? voucher-balances { beneficiary: beneficiary, voucher-type: voucher-type })))
  )
    (asserts! (default-to false (map-get? administrators tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (or (is-eq voucher-type FOOD-VOUCHER) (is-eq voucher-type WATER-VOUCHER)) ERR-INVALID-VOUCHER-TYPE)
    (asserts! (is-some (map-get? beneficiaries beneficiary)) ERR-BENEFICIARY-NOT-FOUND)
    
    ;; Record issuance
    (map-set voucher-issuances issuance-id {
      beneficiary: beneficiary,
      voucher-type: voucher-type,
      amount: amount,
      issued-by: tx-sender,
      issued-at: current-time,
      expires-at: expires-at
    })
    
    ;; Update balance
    (map-set voucher-balances { beneficiary: beneficiary, voucher-type: voucher-type } {
      balance: (+ (get balance current-balance) amount),
      last-updated: current-time
    })
    
    ;; Update counters
    (var-set issuance-counter issuance-id)
    (var-set total-vouchers-issued (+ (var-get total-vouchers-issued) amount))
    
    ;; Update statistics
    (let ((current-stats (default-to { total-issued: u0, total-redeemed: u0, active-vouchers: u0 }
                           (map-get? voucher-stats voucher-type))))
      (map-set voucher-stats voucher-type {
        total-issued: (+ (get total-issued current-stats) amount),
        total-redeemed: (get total-redeemed current-stats),
        active-vouchers: (+ (get active-vouchers current-stats) amount)
      })
    )
    
    (ok issuance-id)
  )
)

;; Redeem vouchers for supplies
(define-public (redeem-vouchers (voucher-type uint) (amount uint) (item-description (string-ascii 50)))
  (let (
    (current-time burn-block-height)
    (redemption-id (+ (var-get redemption-counter) u1))
    (current-balance (unwrap! (map-get? voucher-balances { beneficiary: tx-sender, voucher-type: voucher-type })
                               ERR-INSUFFICIENT-BALANCE))
  )
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (or (is-eq voucher-type FOOD-VOUCHER) (is-eq voucher-type WATER-VOUCHER)) ERR-INVALID-VOUCHER-TYPE)
    (asserts! (>= (get balance current-balance) amount) ERR-INSUFFICIENT-BALANCE)
    
    ;; Record redemption
    (map-set voucher-redemptions redemption-id {
      beneficiary: tx-sender,
      voucher-type: voucher-type,
      amount: amount,
      redeemed-at: current-time,
      item-received: item-description
    })
    
    ;; Update balance
    (map-set voucher-balances { beneficiary: tx-sender, voucher-type: voucher-type } {
      balance: (- (get balance current-balance) amount),
      last-updated: current-time
    })
    
    ;; Update counters
    (var-set redemption-counter redemption-id)
    (var-set total-vouchers-redeemed (+ (var-get total-vouchers-redeemed) amount))
    
    ;; Update statistics
    (let ((current-stats (unwrap! (map-get? voucher-stats voucher-type) ERR-INVALID-VOUCHER-TYPE)))
      (map-set voucher-stats voucher-type {
        total-issued: (get total-issued current-stats),
        total-redeemed: (+ (get total-redeemed current-stats) amount),
        active-vouchers: (- (get active-vouchers current-stats) amount)
      })
    )
    
    (ok redemption-id)
  )
)

;; Read-only functions

;; Check if principal is administrator
(define-read-only (is-administrator (admin principal))
  (default-to false (map-get? administrators admin))
)

;; Get beneficiary details
(define-read-only (get-beneficiary (beneficiary principal))
  (map-get? beneficiaries beneficiary)
)

;; Get voucher balance
(define-read-only (get-voucher-balance (beneficiary principal) (voucher-type uint))
  (map-get? voucher-balances { beneficiary: beneficiary, voucher-type: voucher-type })
)

;; Get issuance details
(define-read-only (get-issuance (issuance-id uint))
  (map-get? voucher-issuances issuance-id)
)

;; Get redemption details
(define-read-only (get-redemption (redemption-id uint))
  (map-get? voucher-redemptions redemption-id)
)

;; Get voucher statistics
(define-read-only (get-voucher-stats (voucher-type uint))
  (map-get? voucher-stats voucher-type)
)

;; Get total statistics
(define-read-only (get-total-stats)
  {
    total-issued: (var-get total-vouchers-issued),
    total-redeemed: (var-get total-vouchers-redeemed),
    issuance-count: (var-get issuance-counter),
    redemption-count: (var-get redemption-counter)
  }
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (var-get contract-owner)
)
