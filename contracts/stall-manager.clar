;; Marklease - Stall Manager Contract
;; Purpose: Manage market stalls, operators, and availability
;; Note: No cross-contract calls or trait usage

;; ------------------------------
;; Constants and Errors
;; ------------------------------
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-OPERATOR-EXISTS (err u101))
(define-constant ERR-OPERATOR-NOT-FOUND (err u102))
(define-constant ERR-STALL-EXISTS (err u103))
(define-constant ERR-STALL-NOT-FOUND (err u104))
(define-constant ERR-INVALID-LOCATION (err u105))
(define-constant ERR-INVALID-SIZE (err u106))
(define-constant ERR-INVALID-RATE (err u107))
(define-constant ERR-STALL-NOT-AVAILABLE (err u108))
(define-constant ERR-PAUSED (err u109))

;; ------------------------------
;; Data Vars
;; ------------------------------
(define-data-var paused bool false)
(define-data-var next-stall-id uint u1)
(define-data-var total-stalls uint u0)
(define-data-var total-operators uint u0)
(define-data-var platform-fee-rate uint u250) ;; 2.5% in basis points

;; ------------------------------
;; Operator Management
;; ------------------------------
(define-map operators
  principal
  {
    name: (string-ascii 64),
    location: (string-ascii 128),
    registered-at: uint,
    active: bool,
    total-stalls: uint,
    total-revenue: uint
  }
)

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

(define-public (register-operator (name (string-ascii 64)) (location (string-ascii 128)))
  (begin
    (asserts! (not (var-get paused)) ERR-PAUSED)
    (asserts! (is-none (map-get? operators tx-sender)) ERR-OPERATOR-EXISTS)
    (asserts! (> (len name) u0) ERR-INVALID-LOCATION)
    (asserts! (> (len location) u0) ERR-INVALID-LOCATION)
    
    (map-set operators tx-sender {
      name: name,
      location: location,
      registered-at: burn-block-height,
      active: true,
      total-stalls: u0,
      total-revenue: u0
    })
    
    (var-set total-operators (+ (var-get total-operators) u1))
    (ok true)
  )
)

(define-public (update-operator-status (operator principal) (active bool))
  (let ((op (unwrap! (map-get? operators operator) ERR-OPERATOR-NOT-FOUND)))
    (asserts! (or (is-admin tx-sender) (is-eq tx-sender operator)) ERR-NOT-AUTHORIZED)
    (map-set operators operator (merge op { active: active }))
    (ok true)
  )
)

;; ------------------------------
;; Stall Management
;; ------------------------------
(define-map stalls
  uint
  {
    operator: principal,
    location: (string-ascii 128),
    size: uint,                    ;; Size in square meters
    daily-rate: uint,              ;; Rate in micro-STX per day
    available: bool,
    created-at: uint,
    updated-at: uint,
    total-revenue: uint,
    lease-count: uint
  }
)

(define-map operator-stalls principal (list 100 uint))

(define-read-only (is-operator (who principal))
  (match (map-get? operators who)
    op (get active op)
    false
  )
)

(define-public (register-stall 
  (location (string-ascii 128))
  (size uint)
  (daily-rate uint)
)
  (let 
    (
      (stall-id (var-get next-stall-id))
      (operator-profile (unwrap! (map-get? operators tx-sender) ERR-OPERATOR-NOT-FOUND))
    )
    (asserts! (not (var-get paused)) ERR-PAUSED)
    (asserts! (get active operator-profile) ERR-NOT-AUTHORIZED)
    (asserts! (> (len location) u0) ERR-INVALID-LOCATION)
    (asserts! (> size u0) ERR-INVALID-SIZE)
    (asserts! (> daily-rate u0) ERR-INVALID-RATE)
    
    ;; Create stall record
    (map-set stalls stall-id {
      operator: tx-sender,
      location: location,
      size: size,
      daily-rate: daily-rate,
      available: true,
      created-at: burn-block-height,
      updated-at: burn-block-height,
      total-revenue: u0,
      lease-count: u0
    })
    
    ;; Update operator stall list
    (let ((current-stalls (default-to (list) (map-get? operator-stalls tx-sender))))
      (map-set operator-stalls tx-sender (unwrap! (as-max-len? (append current-stalls stall-id) u100) ERR-INVALID-SIZE))
    )
    
    ;; Update counters
    (var-set next-stall-id (+ stall-id u1))
    (var-set total-stalls (+ (var-get total-stalls) u1))
    (map-set operators tx-sender (merge operator-profile {
      total-stalls: (+ (get total-stalls operator-profile) u1)
    }))
    
    (ok stall-id)
  )
)

(define-public (update-stall-rate (stall-id uint) (new-rate uint))
  (let ((stall (unwrap! (map-get? stalls stall-id) ERR-STALL-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get operator stall)) ERR-NOT-AUTHORIZED)
    (asserts! (> new-rate u0) ERR-INVALID-RATE)
    
    (map-set stalls stall-id (merge stall {
      daily-rate: new-rate,
      updated-at: burn-block-height
    }))
    
    (ok true)
  )
)

(define-public (toggle-stall-availability (stall-id uint))
  (let ((stall (unwrap! (map-get? stalls stall-id) ERR-STALL-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get operator stall)) ERR-NOT-AUTHORIZED)
    
    (map-set stalls stall-id (merge stall {
      available: (not (get available stall)),
      updated-at: burn-block-height
    }))
    
    (ok (get available (unwrap! (map-get? stalls stall-id) ERR-STALL-NOT-FOUND)))
  )
)

;; For lease-tracker to update stall stats
(define-public (update-stall-revenue (stall-id uint) (revenue uint))
  (let ((stall (unwrap! (map-get? stalls stall-id) ERR-STALL-NOT-FOUND)))
    ;; Only allow contract calls (simplified - in real implementation would check specific contracts)
    (map-set stalls stall-id (merge stall {
      total-revenue: (+ (get total-revenue stall) revenue),
      lease-count: (+ (get lease-count stall) u1),
      updated-at: burn-block-height
    }))
    
    ;; Update operator revenue
    (let ((operator-profile (unwrap! (map-get? operators (get operator stall)) ERR-OPERATOR-NOT-FOUND)))
      (map-set operators (get operator stall) (merge operator-profile {
        total-revenue: (+ (get total-revenue operator-profile) revenue)
      }))
    )
    
    (ok true)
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

(define-public (set-platform-fee-rate (new-rate uint))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-rate u1000) ERR-INVALID-RATE) ;; Max 10%
    (var-set platform-fee-rate new-rate)
    (ok true)
  )
)

;; ------------------------------
;; Read-only Functions
;; ------------------------------
(define-read-only (get-operator (operator principal))
  (map-get? operators operator)
)

(define-read-only (get-stall (stall-id uint))
  (map-get? stalls stall-id)
)

(define-read-only (get-operator-stalls (operator principal))
  (map-get? operator-stalls operator)
)

(define-read-only (get-platform-stats)
  {
    total-stalls: (var-get total-stalls),
    total-operators: (var-get total-operators),
    platform-fee-rate: (var-get platform-fee-rate),
    paused: (var-get paused),
    next-stall-id: (var-get next-stall-id)
  }
)

(define-read-only (is-stall-available (stall-id uint))
  (match (map-get? stalls stall-id)
    stall (get available stall)
    false
  )
)

(define-read-only (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-rate)) u10000)
)

