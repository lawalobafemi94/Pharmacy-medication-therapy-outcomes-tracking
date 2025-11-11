;; therapy-outcomes-tracker
;; Clinical pharmacy platform for measuring medication effectiveness, tracking adverse events, and optimizing therapeutic outcomes

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-data (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-therapy-not-active (err u105))
(define-constant err-therapy-completed (err u106))

;; Data Variables
(define-data-var patient-counter uint u0)
(define-data-var therapy-counter uint u0)
(define-data-var outcome-counter uint u0)
(define-data-var adverse-event-counter uint u0)

;; Data Maps

;; Patient enrollment data
(define-map patients
  { patient-id: uint }
  {
    patient-hash: (buff 32),
    provider: principal,
    enrolled-at: uint,
    status: (string-ascii 20),
    total-therapies: uint
  }
)

;; Therapy regimen tracking
(define-map therapies
  { therapy-id: uint }
  {
    patient-id: uint,
    medication-hash: (buff 32),
    provider: principal,
    started-at: uint,
    completed-at: uint,
    status: (string-ascii 20),
    baseline-score: uint,
    target-score: uint,
    current-score: uint,
    adherence-rate: uint
  }
)

;; Outcome measurements
(define-map outcomes
  { outcome-id: uint }
  {
    therapy-id: uint,
    measured-at: uint,
    clinical-score: uint,
    symptom-improvement: uint,
    quality-of-life: uint,
    provider-notes-hash: (buff 32),
    recorded-by: principal
  }
)

;; Adverse event reports
(define-map adverse-events
  { event-id: uint }
  {
    therapy-id: uint,
    reported-at: uint,
    severity: uint,
    event-type-hash: (buff 32),
    action-taken: (string-ascii 50),
    resolved: bool,
    reported-by: principal
  }
)

;; Patient to therapy mapping
(define-map patient-therapies
  { patient-id: uint, therapy-index: uint }
  { therapy-id: uint }
)

;; Therapy to outcomes mapping
(define-map therapy-outcomes
  { therapy-id: uint, outcome-index: uint }
  { outcome-id: uint }
)

;; Therapy to adverse events mapping
(define-map therapy-events
  { therapy-id: uint, event-index: uint }
  { event-id: uint }
)

;; Outcome counter per therapy
(define-map therapy-outcome-count
  { therapy-id: uint }
  { count: uint }
)

;; Adverse event counter per therapy
(define-map therapy-event-count
  { therapy-id: uint }
  { count: uint }
)

;; Private Functions

(define-private (is-provider (therapy-id uint) (caller principal))
  (match (map-get? therapies { therapy-id: therapy-id })
    therapy (is-eq (get provider therapy) caller)
    false
  )
)

;; Public Functions

;; Enroll a new patient for therapy tracking
(define-public (enroll-patient (patient-hash (buff 32)))
  (let
    (
      (new-patient-id (+ (var-get patient-counter) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    (asserts! (> (len patient-hash) u0) err-invalid-data)
    
    (map-set patients
      { patient-id: new-patient-id }
      {
        patient-hash: patient-hash,
        provider: tx-sender,
        enrolled-at: stacks-block-height,
        status: "active",
        total-therapies: u0
      }
    )
    
    (var-set patient-counter new-patient-id)
    (ok new-patient-id)
  )
)

;; Start a new medication therapy
(define-public (start-therapy (patient-id uint) (medication-hash (buff 32)) (baseline-score uint) (target-score uint))
  (let
    (
      (new-therapy-id (+ (var-get therapy-counter) u1))
      (patient (unwrap! (map-get? patients { patient-id: patient-id }) err-not-found))
      (therapy-index (get total-therapies patient))
    )
    (asserts! (> (len medication-hash) u0) err-invalid-data)
    (asserts! (<= baseline-score u100) err-invalid-data)
    (asserts! (<= target-score u100) err-invalid-data)
    (asserts! (is-eq (get status patient) "active") err-invalid-data)
    
    (map-set therapies
      { therapy-id: new-therapy-id }
      {
        patient-id: patient-id,
        medication-hash: medication-hash,
        provider: tx-sender,
        started-at: stacks-block-height,
        completed-at: u0,
        status: "active",
        baseline-score: baseline-score,
        target-score: target-score,
        current-score: baseline-score,
        adherence-rate: u100
      }
    )
    
    (map-set patient-therapies
      { patient-id: patient-id, therapy-index: therapy-index }
      { therapy-id: new-therapy-id }
    )
    
    (map-set patients
      { patient-id: patient-id }
      (merge patient { total-therapies: (+ therapy-index u1) })
    )
    
    (map-set therapy-outcome-count
      { therapy-id: new-therapy-id }
      { count: u0 }
    )
    
    (map-set therapy-event-count
      { therapy-id: new-therapy-id }
      { count: u0 }
    )
    
    (var-set therapy-counter new-therapy-id)
    (ok new-therapy-id)
  )
)

;; Record a therapy outcome measurement
(define-public (record-outcome (therapy-id uint) (clinical-score uint) (symptom-improvement uint) (quality-of-life uint) (notes-hash (buff 32)))
  (let
    (
      (new-outcome-id (+ (var-get outcome-counter) u1))
      (therapy (unwrap! (map-get? therapies { therapy-id: therapy-id }) err-not-found))
      (outcome-count-data (unwrap! (map-get? therapy-outcome-count { therapy-id: therapy-id }) err-not-found))
      (outcome-index (get count outcome-count-data))
    )
    (asserts! (is-provider therapy-id tx-sender) err-unauthorized)
    (asserts! (is-eq (get status therapy) "active") err-therapy-not-active)
    (asserts! (<= clinical-score u100) err-invalid-data)
    (asserts! (<= symptom-improvement u100) err-invalid-data)
    (asserts! (<= quality-of-life u100) err-invalid-data)
    
    (map-set outcomes
      { outcome-id: new-outcome-id }
      {
        therapy-id: therapy-id,
        measured-at: stacks-block-height,
        clinical-score: clinical-score,
        symptom-improvement: symptom-improvement,
        quality-of-life: quality-of-life,
        provider-notes-hash: notes-hash,
        recorded-by: tx-sender
      }
    )
    
    (map-set therapy-outcomes
      { therapy-id: therapy-id, outcome-index: outcome-index }
      { outcome-id: new-outcome-id }
    )
    
    (map-set therapy-outcome-count
      { therapy-id: therapy-id }
      { count: (+ outcome-index u1) }
    )
    
    (map-set therapies
      { therapy-id: therapy-id }
      (merge therapy { current-score: clinical-score })
    )
    
    (var-set outcome-counter new-outcome-id)
    (ok new-outcome-id)
  )
)

;; Report an adverse event
(define-public (report-adverse-event (therapy-id uint) (severity uint) (event-type-hash (buff 32)) (action-taken (string-ascii 50)))
  (let
    (
      (new-event-id (+ (var-get adverse-event-counter) u1))
      (therapy (unwrap! (map-get? therapies { therapy-id: therapy-id }) err-not-found))
      (event-count-data (unwrap! (map-get? therapy-event-count { therapy-id: therapy-id }) err-not-found))
      (event-index (get count event-count-data))
    )
    (asserts! (is-provider therapy-id tx-sender) err-unauthorized)
    (asserts! (is-eq (get status therapy) "active") err-therapy-not-active)
    (asserts! (<= severity u5) err-invalid-data)
    (asserts! (> (len event-type-hash) u0) err-invalid-data)
    
    (map-set adverse-events
      { event-id: new-event-id }
      {
        therapy-id: therapy-id,
        reported-at: stacks-block-height,
        severity: severity,
        event-type-hash: event-type-hash,
        action-taken: action-taken,
        resolved: false,
        reported-by: tx-sender
      }
    )
    
    (map-set therapy-events
      { therapy-id: therapy-id, event-index: event-index }
      { event-id: new-event-id }
    )
    
    (map-set therapy-event-count
      { therapy-id: therapy-id }
      { count: (+ event-index u1) }
    )
    
    (var-set adverse-event-counter new-event-id)
    (ok new-event-id)
  )
)

;; Update therapy adherence rate
(define-public (update-adherence (therapy-id uint) (adherence-rate uint))
  (let
    (
      (therapy (unwrap! (map-get? therapies { therapy-id: therapy-id }) err-not-found))
    )
    (asserts! (is-provider therapy-id tx-sender) err-unauthorized)
    (asserts! (is-eq (get status therapy) "active") err-therapy-not-active)
    (asserts! (<= adherence-rate u100) err-invalid-data)
    
    (map-set therapies
      { therapy-id: therapy-id }
      (merge therapy { adherence-rate: adherence-rate })
    )
    
    (ok true)
  )
)

;; Complete a therapy
(define-public (complete-therapy (therapy-id uint))
  (let
    (
      (therapy (unwrap! (map-get? therapies { therapy-id: therapy-id }) err-not-found))
    )
    (asserts! (is-provider therapy-id tx-sender) err-unauthorized)
    (asserts! (is-eq (get status therapy) "active") err-therapy-not-active)
    
    (map-set therapies
      { therapy-id: therapy-id }
      (merge therapy {
        status: "completed",
        completed-at: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; Resolve an adverse event
(define-public (resolve-adverse-event (event-id uint))
  (let
    (
      (event (unwrap! (map-get? adverse-events { event-id: event-id }) err-not-found))
      (therapy-id (get therapy-id event))
    )
    (asserts! (is-provider therapy-id tx-sender) err-unauthorized)
    (asserts! (not (get resolved event)) err-invalid-data)
    
    (map-set adverse-events
      { event-id: event-id }
      (merge event { resolved: true })
    )
    
    (ok true)
  )
)

;; Read-Only Functions

;; Get patient information
(define-read-only (get-patient-info (patient-id uint))
  (ok (map-get? patients { patient-id: patient-id }))
)

;; Get therapy details
(define-read-only (get-therapy-details (therapy-id uint))
  (ok (map-get? therapies { therapy-id: therapy-id }))
)

;; Get outcome details
(define-read-only (get-outcome (outcome-id uint))
  (ok (map-get? outcomes { outcome-id: outcome-id }))
)

;; Get adverse event details
(define-read-only (get-adverse-event (event-id uint))
  (ok (map-get? adverse-events { event-id: event-id }))
)

;; Get therapy outcome count
(define-read-only (get-therapy-outcome-count (therapy-id uint))
  (ok (map-get? therapy-outcome-count { therapy-id: therapy-id }))
)

;; Get therapy adverse event count
(define-read-only (get-therapy-event-count (therapy-id uint))
  (ok (map-get? therapy-event-count { therapy-id: therapy-id }))
)

;; Get specific therapy outcome by index
(define-read-only (get-therapy-outcome-by-index (therapy-id uint) (outcome-index uint))
  (ok (map-get? therapy-outcomes { therapy-id: therapy-id, outcome-index: outcome-index }))
)

;; Get specific adverse event by index
(define-read-only (get-therapy-event-by-index (therapy-id uint) (event-index uint))
  (ok (map-get? therapy-events { therapy-id: therapy-id, event-index: event-index }))
)

;; Get patient therapy by index
(define-read-only (get-patient-therapy (patient-id uint) (therapy-index uint))
  (ok (map-get? patient-therapies { patient-id: patient-id, therapy-index: therapy-index }))
)

;; Calculate therapy effectiveness score
(define-read-only (calculate-effectiveness (therapy-id uint))
  (match (map-get? therapies { therapy-id: therapy-id })
    therapy
      (let
        (
          (baseline (get baseline-score therapy))
          (current (get current-score therapy))
          (target (get target-score therapy))
          (adherence (get adherence-rate therapy))
          (improvement (if (>= current baseline)
                          (- current baseline)
                          u0))
          (goal-progress (if (> target baseline)
                            (/ (* improvement u100) (- target baseline))
                            u0))
          (effectiveness (/ (+ goal-progress adherence) u2))
        )
        (ok effectiveness)
      )
    err-not-found
  )
)

;; Get current counters
(define-read-only (get-patient-counter)
  (ok (var-get patient-counter))
)

(define-read-only (get-therapy-counter)
  (ok (var-get therapy-counter))
)

(define-read-only (get-outcome-counter)
  (ok (var-get outcome-counter))
)

(define-read-only (get-adverse-event-counter)
  (ok (var-get adverse-event-counter))
)

;; title: therapy-outcomes-tracker
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

