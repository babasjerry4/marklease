;; Marklease - Lease Tracker Contract
;; Purpose: Manage lease agreements, payments, deposits, and dispute resolution
;; Note: No cross-contract calls or trait usage

;; ------------------------------
;; Constants and Errors
;; ------------------------------
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-LEASE-NOT-FOUND (err u201))
(define-constant ERR-LEASE-EXISTS (err u202))
(define-constant ERR-STALL-NOT-AVAILABLE (err u203))
(define-constant ERR-INVALID-DURATION (err u204))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u205))
(define-constant ERR-LEASE-EXPIRED (err u206))
(define-constant ERR-LEASE-ALREADY-APPROVED (err u207))
(define-constant ERR-DEPOSIT-ALREADY-PAID (err u208))
(define-constant ERR-DEPOSIT-NOT-PAID (err u209))
(define-constant ERR-LEASE-NOT-ACTIVE (err u210))
(define-constant ERR-PAUSED (err u211))
(define-constant ERR-INVALID-AMOUNT (err u212))
(define-constant ERR-LEASE-NOT-COMPLETED (err u213))

;; Lease states
(define-constant LEASE-PENDING u1)
(define-constant LEASE-ACTIVE u2)
(define-constant LEASE-COMPLETED u3)
(define-constant LEASE-VIOLATED u4)
(define-constant LEASE-DISPUTED u5)
(define-constant LEASE-CANCELLED u6)

;; ------------------------------
;; Data Vars
;; ------------------------------
(define-data-var paused bool false)
(define-data-var next-lease-id uint u1)
(define-data-var total-leases uint u0)
(define-data-var total-vendors uint u0)
(define-data-var deposit-multiplier uint u200) ;; 2x daily rate for deposit
(define-data-var platform-fee-rate uint u250) ;; 2.5% in basis points

;; ------------------------------
;; Admin Management
;; ------------------------------
(define-map admins principal bool)

(define-read-only (is-admin (who principal))
  (or (is-eq who CONTRACT-OWNER)
      (default-to false (map-get? admins who)))
)

(define-public (add-admin (who principal))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (map-set admins who true)
    (ok true)
  )
)

(define-public (remove-admin (who principal))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (map-delete admins who)
    (ok true)
  )
)

;; ------------------------------
;; Vendor Management
;; ------------------------------
(define-map vendors
  principal
  {
    name: (string-ascii 64),
    registered-at: uint,
    total-leases: uint,
    total-spent: uint,
    reputation-score: uint, ;; 0-1000 scale
    active: bool
  }
)

(define-public (register-vendor (name (string-ascii 64)))
  (begin
    (asserts! (not (var-get paused)) ERR-PAUSED)
    (asserts! (is-none (map-get? vendors tx-sender)) ERR-LEASE-EXISTS)
    (asserts! (> (len name) u0) ERR-INVALID-AMOUNT)
    
    (map-set vendors tx-sender {
      name: name,
      registered-at: burn-block-height,
      total-leases: u0,
      total-spent: u0,
      reputation-score: u500, ;; Start with neutral reputation
      active: true
    })
    
    (var-set total-vendors (+ (var-get total-vendors) u1))
    (ok true)
  )
)

;; ------------------------------
;; Lease Management
;; ------------------------------
(define-map leases
  uint
  {
    vendor: principal,
    stall-id: uint,
    start-date: uint,
    end-date: uint,
    duration-days: uint,
    daily-rate: uint,
    total-rent: uint,
    deposit-amount: uint,
    deposit-paid: bool,
    rent-paid: bool,
    status: uint,
    created-at: uint,
    approved-at: (optional uint),
    completed-at: (optional uint),
    penalty-amount: uint
  }
)

(define-map lease-payments
  uint
  {
    total-paid: uint,
    deposit-tx: (optional uint),
    rent-tx: (optional uint),
    refund-claimed: bool,
    penalty-applied: bool
  }
)

(define-map vendor-leases principal (list 50 uint))

(define-public (create-lease 
  (stall-id uint) 
  (start-date uint) 
  (duration-days uint)
)
  (let 
    (
      (lease-id (var-get next-lease-id))
      (vendor-profile (unwrap! (map-get? vendors tx-sender) ERR-NOT-AUTHORIZED))
      ;; Simplified - in real implementation would call stall-manager contract
      (daily-rate u1000000) ;; 1 STX per day as example
    )
    (asserts! (not (var-get paused)) ERR-PAUSED)
    (asserts! (get active vendor-profile) ERR-NOT-AUTHORIZED)
    (asserts! (> duration-days u0) ERR-INVALID-DURATION)
    (asserts! (<= duration-days u365) ERR-INVALID-DURATION) ;; Max 1 year
    (asserts! (> start-date burn-block-height) ERR-INVALID-DURATION)
    
    (let 
      (
        (end-date (+ start-date (* duration-days u144))) ;; ~144 blocks per day
        (total-rent (* daily-rate duration-days))
        (deposit-amount (/ (* daily-rate (var-get deposit-multiplier)) u100))
      )
      
      ;; Create lease record
      (map-set leases lease-id {
        vendor: tx-sender,
        stall-id: stall-id,
        start-date: start-date,
        end-date: end-date,
        duration-days: duration-days,
        daily-rate: daily-rate,
        total-rent: total-rent,
        deposit-amount: deposit-amount,
        deposit-paid: false,
        rent-paid: false,
        status: LEASE-PENDING,
        created-at: burn-block-height,
        approved-at: none,
        completed-at: none,
        penalty-amount: u0
      })
      
      ;; Initialize payment record
      (map-set lease-payments lease-id {
        total-paid: u0,
        deposit-tx: none,
        rent-tx: none,
        refund-claimed: false,
        penalty-applied: false
      })
      
      ;; Update vendor lease list
      (let ((current-leases (default-to (list) (map-get? vendor-leases tx-sender))))
        (map-set vendor-leases tx-sender (unwrap! (as-max-len? (append current-leases lease-id) u50) ERR-INVALID-DURATION))
      )
      
      ;; Update counters
      (var-set next-lease-id (+ lease-id u1))
      (var-set total-leases (+ (var-get total-leases) u1))
      
      (ok lease-id)
    )
  )
)

(define-public (approve-lease (lease-id uint))
  (let ((lease (unwrap! (map-get? leases lease-id) ERR-LEASE-NOT-FOUND)))
    ;; Simplified - in real implementation would verify caller is stall operator
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status lease) LEASE-PENDING) ERR-LEASE-ALREADY-APPROVED)
    
    (map-set leases lease-id (merge lease {
      status: LEASE-ACTIVE,
      approved-at: (some burn-block-height)
    }))
    
    (ok true)
  )
)

(define-public (pay-deposit (lease-id uint))
  (let 
    (
      (lease (unwrap! (map-get? leases lease-id) ERR-LEASE-NOT-FOUND))
      (payment (unwrap! (map-get? lease-payments lease-id) ERR-LEASE-NOT-FOUND))
    )
    (asserts! (not (var-get paused)) ERR-PAUSED)
    (asserts! (is-eq tx-sender (get vendor lease)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get deposit-paid lease)) ERR-DEPOSIT-ALREADY-PAID)
    (asserts! (is-eq (get status lease) LEASE-ACTIVE) ERR-LEASE-NOT-ACTIVE)
    
    ;; Transfer deposit to contract
    (try! (stx-transfer? (get deposit-amount lease) tx-sender (as-contract tx-sender)))
    
    ;; Update records
    (map-set leases lease-id (merge lease { deposit-paid: true }))
    (map-set lease-payments lease-id (merge payment {
      total-paid: (+ (get total-paid payment) (get deposit-amount lease)),
      deposit-tx: (some burn-block-height)
    }))
    
    (ok true)
  )
)

(define-public (pay-rent (lease-id uint))
  (let 
    (
      (lease (unwrap! (map-get? leases lease-id) ERR-LEASE-NOT-FOUND))
      (payment (unwrap! (map-get? lease-payments lease-id) ERR-LEASE-NOT-FOUND))
    )
    (asserts! (not (var-get paused)) ERR-PAUSED)
    (asserts! (is-eq tx-sender (get vendor lease)) ERR-NOT-AUTHORIZED)
    (asserts! (get deposit-paid lease) ERR-DEPOSIT-NOT-PAID)
    (asserts! (not (get rent-paid lease)) ERR-DEPOSIT-ALREADY-PAID)
    (asserts! (is-eq (get status lease) LEASE-ACTIVE) ERR-LEASE-NOT-ACTIVE)
    
    ;; Transfer rent to contract
    (try! (stx-transfer? (get total-rent lease) tx-sender (as-contract tx-sender)))
    
    ;; Update records
    (map-set leases lease-id (merge lease { rent-paid: true }))
    (map-set lease-payments lease-id (merge payment {
      total-paid: (+ (get total-paid payment) (get total-rent lease)),
      rent-tx: (some burn-block-height)
    }))
    
    ;; Update vendor stats
    (let ((vendor-profile (unwrap! (map-get? vendors tx-sender) ERR-NOT-AUTHORIZED)))
      (map-set vendors tx-sender (merge vendor-profile {
        total-leases: (+ (get total-leases vendor-profile) u1),
        total-spent: (+ (get total-spent vendor-profile) (get total-rent lease))
      }))
    )
    
    (ok true)
  )
)

(define-public (complete-lease (lease-id uint))
  (let ((lease (unwrap! (map-get? leases lease-id) ERR-LEASE-NOT-FOUND)))
    ;; Simplified - in real implementation would verify caller is stall operator or automatic
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status lease) LEASE-ACTIVE) ERR-LEASE-NOT-ACTIVE)
    (asserts! (get deposit-paid lease) ERR-DEPOSIT-NOT-PAID)
    (asserts! (get rent-paid lease) ERR-DEPOSIT-NOT-PAID)
    
    (map-set leases lease-id (merge lease {
      status: LEASE-COMPLETED,
      completed-at: (some burn-block-height)
    }))
    
    (ok true)
  )
)

(define-public (claim-deposit-refund (lease-id uint))
  (let 
    (
      (lease (unwrap! (map-get? leases lease-id) ERR-LEASE-NOT-FOUND))
      (payment (unwrap! (map-get? lease-payments lease-id) ERR-LEASE-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get vendor lease)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status lease) LEASE-COMPLETED) ERR-LEASE-NOT-COMPLETED)
    (asserts! (not (get refund-claimed payment)) ERR-DEPOSIT-ALREADY-PAID)
    
    ;; Calculate refund amount (deposit minus any penalties)
    (let ((refund-amount (- (get deposit-amount lease) (get penalty-amount lease))))
      (asserts! (> refund-amount u0) ERR-INVALID-AMOUNT)
      
      ;; Transfer refund
      (try! (as-contract (stx-transfer? refund-amount tx-sender (get vendor lease))))
      
      ;; Update payment record
      (map-set lease-payments lease-id (merge payment { refund-claimed: true }))
      
      (ok refund-amount)
    )
  )
)

;; ------------------------------
;; Administrative Functions
;; ------------------------------
(define-public (pause)
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (var-set paused true)
    (ok true)
  )
)

(define-public (unpause)
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (var-set paused false)
    (ok true)
  )
)

(define-public (set-deposit-multiplier (new-multiplier uint))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= new-multiplier u100) (<= new-multiplier u500)) ERR-INVALID-AMOUNT)
    (var-set deposit-multiplier new-multiplier)
    (ok true)
  )
)

(define-public (process-penalty (lease-id uint) (penalty-amount uint))
  (let ((lease (unwrap! (map-get? leases lease-id) ERR-LEASE-NOT-FOUND)))
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status lease) LEASE-ACTIVE) ERR-LEASE-NOT-ACTIVE)
    
    (map-set leases lease-id (merge lease {
      penalty-amount: penalty-amount,
      status: LEASE-VIOLATED
    }))
    
    (ok true)
  )
)

;; ------------------------------
;; Read-only Functions
;; ------------------------------
(define-read-only (get-vendor (vendor principal))
  (map-get? vendors vendor)
)

(define-read-only (get-lease (lease-id uint))
  (map-get? leases lease-id)
)

(define-read-only (get-lease-payment (lease-id uint))
  (map-get? lease-payments lease-id)
)

(define-read-only (get-vendor-leases (vendor principal))
  (map-get? vendor-leases vendor)
)

(define-read-only (get-platform-stats)
  {
    total-leases: (var-get total-leases),
    total-vendors: (var-get total-vendors),
    deposit-multiplier: (var-get deposit-multiplier),
    platform-fee-rate: (var-get platform-fee-rate),
    paused: (var-get paused),
    next-lease-id: (var-get next-lease-id)
  }
)

(define-read-only (calculate-lease-cost (daily-rate uint) (duration-days uint))
  (let 
    (
      (total-rent (* daily-rate duration-days))
      (deposit-amount (/ (* daily-rate (var-get deposit-multiplier)) u100))
      (platform-fee (/ (* total-rent (var-get platform-fee-rate)) u10000))
    )
    {
      total-rent: total-rent,
      deposit-amount: deposit-amount,
      platform-fee: platform-fee,
      total-cost: (+ total-rent deposit-amount platform-fee)
    }
  )
)

