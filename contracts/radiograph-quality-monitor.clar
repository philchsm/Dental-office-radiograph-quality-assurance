;; Radiograph Quality Monitor Contract
;; Manages dental imaging equipment testing, radiation exposure monitoring, image quality assessment,
;; and ensures radiation safety compliance for dental radiographic systems

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-threshold-exceeded (err u105))

;; Equipment types
(define-constant equipment-intraoral u1)
(define-constant equipment-panoramic u2)
(define-constant equipment-cbct u3)
(define-constant equipment-cephalometric u4)

;; Test types
(define-constant test-timer-accuracy u1)
(define-constant test-radiation-output u2)
(define-constant test-image-quality u3)
(define-constant test-collimation u4)
(define-constant test-safety-devices u5)

;; Exposure types
(define-constant exposure-patient u1)
(define-constant exposure-staff u2)
(define-constant exposure-qc u3)

;; Certification status
(define-constant status-certified u1)
(define-constant status-expired u2)
(define-constant status-pending u3)
(define-constant status-failed u4)

;; Quality scores (1-5 scale)
(define-constant quality-excellent u5)
(define-constant quality-good u4)
(define-constant quality-acceptable u3)
(define-constant quality-poor u2)
(define-constant quality-unacceptable u1)

;; Safety thresholds (in microSieverts for this example)
(define-constant max-patient-dose u1000)
(define-constant max-staff-annual-dose u50000)
(define-constant max-qc-dose u100)

;; Data Variables
(define-data-var equipment-id-nonce uint u0)
(define-data-var test-id-nonce uint u0)
(define-data-var exposure-id-nonce uint u0)
(define-data-var assessment-id-nonce uint u0)
(define-data-var inspection-id-nonce uint u0)

;; Data Maps

;; Imaging Equipment Registry
(define-map imaging-equipment
  { equipment-id: uint }
  {
    equipment-type: uint,
    manufacturer: (string-ascii 50),
    model: (string-ascii 50),
    serial-number: (string-ascii 50),
    installation-date: uint,
    last-inspection: uint,
    certification-status: uint,
    location: (string-ascii 50),
    owner: principal,
    is-active: bool
  }
)

;; Equipment Test Records
(define-map equipment-tests
  { test-id: uint }
  {
    equipment-id: uint,
    test-date: uint,
    test-type: uint,
    test-results: (string-ascii 300),
    measured-value: uint,
    expected-range-min: uint,
    expected-range-max: uint,
    passed: bool,
    tester: principal,
    next-test-due: uint,
    notes: (string-ascii 200)
  }
)

;; Radiation Exposure Logs
(define-map exposure-logs
  { exposure-id: uint }
  {
    equipment-id: uint,
    exposure-date: uint,
    subject-id: (string-ascii 50),
    exposure-type: uint,
    radiation-dose: uint,
    exposure-reason: (string-ascii 100),
    recorded-by: principal,
    exceeds-threshold: bool
  }
)

;; Image Quality Assessments
(define-map quality-assessments
  { assessment-id: uint }
  {
    equipment-id: uint,
    assessment-date: uint,
    quality-score: uint,
    density-rating: uint,
    contrast-rating: uint,
    sharpness-rating: uint,
    artifacts-identified: (string-ascii 200),
    overall-passed: bool,
    corrective-action: (string-ascii 300),
    assessor: principal
  }
)

;; Safety Inspections
(define-map safety-inspections
  { inspection-id: uint }
  {
    equipment-id: uint,
    inspection-date: uint,
    inspector: principal,
    items-checked: (string-ascii 300),
    findings: (string-ascii 500),
    compliance-status: bool,
    follow-up-required: bool,
    follow-up-date: (optional uint),
    certification-issued: bool
  }
)

;; Authorization for quality monitors and inspectors
(define-map authorized-monitors
  { user: principal }
  { authorized: bool, role: (string-ascii 30) }
)

;; Equipment test history
(define-map equipment-test-history
  { equipment-id: uint, test-id: uint }
  { recorded: bool }
)

;; Equipment exposure history
(define-map equipment-exposure-history
  { equipment-id: uint, exposure-id: uint }
  { recorded: bool }
)

;; Cumulative staff exposure tracking
(define-map staff-cumulative-exposure
  { staff-id: (string-ascii 50), year: uint }
  { total-dose: uint, last-updated: uint }
)

;; Read-only functions

(define-read-only (get-equipment (equipment-id uint))
  (map-get? imaging-equipment { equipment-id: equipment-id })
)

(define-read-only (get-test-record (test-id uint))
  (map-get? equipment-tests { test-id: test-id })
)

(define-read-only (get-exposure-log (exposure-id uint))
  (map-get? exposure-logs { exposure-id: exposure-id })
)

(define-read-only (get-quality-assessment (assessment-id uint))
  (map-get? quality-assessments { assessment-id: assessment-id })
)

(define-read-only (get-safety-inspection (inspection-id uint))
  (map-get? safety-inspections { inspection-id: inspection-id })
)

(define-read-only (is-authorized-monitor (user principal))
  (default-to false (get authorized (map-get? authorized-monitors { user: user })))
)

(define-read-only (get-monitor-role (user principal))
  (get role (map-get? authorized-monitors { user: user }))
)

(define-read-only (get-staff-exposure (staff-id (string-ascii 50)) (year uint))
  (default-to { total-dose: u0, last-updated: u0 } 
    (map-get? staff-cumulative-exposure { staff-id: staff-id, year: year }))
)

(define-read-only (get-equipment-id-nonce)
  (var-get equipment-id-nonce)
)

(define-read-only (get-test-id-nonce)
  (var-get test-id-nonce)
)

(define-read-only (get-exposure-id-nonce)
  (var-get exposure-id-nonce)
)

(define-read-only (get-assessment-id-nonce)
  (var-get assessment-id-nonce)
)

(define-read-only (get-inspection-id-nonce)
  (var-get inspection-id-nonce)
)

;; Private functions

(define-private (is-owner-or-authorized)
  (or (is-eq tx-sender contract-owner) (is-authorized-monitor tx-sender))
)

(define-private (check-dose-threshold (dose uint) (exposure-type uint))
  (if (is-eq exposure-type exposure-patient)
    (> dose max-patient-dose)
    (if (is-eq exposure-type exposure-qc)
      (> dose max-qc-dose)
      false
    )
  )
)

;; Public functions

;; Authorization management
(define-public (authorize-monitor (user principal) (role (string-ascii 30)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-monitors
      { user: user }
      { authorized: true, role: role }
    ))
  )
)

(define-public (revoke-monitor-authorization (user principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-monitors
      { user: user }
      { authorized: false, role: "" }
    ))
  )
)

;; Equipment management
(define-public (register-equipment
  (equipment-type uint)
  (manufacturer (string-ascii 50))
  (model (string-ascii 50))
  (serial-number (string-ascii 50))
  (installation-date uint)
  (location (string-ascii 50))
)
  (let
    (
      (equipment-id (+ (var-get equipment-id-nonce) u1))
    )
    (asserts! (is-owner-or-authorized) err-unauthorized)
    (asserts! (or (is-eq equipment-type equipment-intraoral)
                  (is-eq equipment-type equipment-panoramic)
                  (is-eq equipment-type equipment-cbct)
                  (is-eq equipment-type equipment-cephalometric)) err-invalid-input)
    (map-set imaging-equipment
      { equipment-id: equipment-id }
      {
        equipment-type: equipment-type,
        manufacturer: manufacturer,
        model: model,
        serial-number: serial-number,
        installation-date: installation-date,
        last-inspection: block-height,
        certification-status: status-pending,
        location: location,
        owner: tx-sender,
        is-active: true
      }
    )
    (var-set equipment-id-nonce equipment-id)
    (ok equipment-id)
  )
)

(define-public (update-equipment-certification (equipment-id uint) (new-status uint))
  (let
    (
      (equipment-data (unwrap! (map-get? imaging-equipment { equipment-id: equipment-id }) err-not-found))
    )
    (asserts! (is-owner-or-authorized) err-unauthorized)
    (asserts! (or (is-eq new-status status-certified)
                  (is-eq new-status status-expired)
                  (is-eq new-status status-pending)
                  (is-eq new-status status-failed)) err-invalid-input)
    (ok (map-set imaging-equipment
      { equipment-id: equipment-id }
      (merge equipment-data { certification-status: new-status })
    ))
  )
)

;; Equipment testing
(define-public (record-equipment-test
  (equipment-id uint)
  (test-type uint)
  (test-results (string-ascii 300))
  (measured-value uint)
  (expected-range-min uint)
  (expected-range-max uint)
  (next-test-interval uint)
  (notes (string-ascii 200))
)
  (let
    (
      (test-id (+ (var-get test-id-nonce) u1))
      (equipment-data (unwrap! (map-get? imaging-equipment { equipment-id: equipment-id }) err-not-found))
      (test-passed (and (>= measured-value expected-range-min) (<= measured-value expected-range-max)))
    )
    (asserts! (is-owner-or-authorized) err-unauthorized)
    (asserts! (or (is-eq test-type test-timer-accuracy)
                  (is-eq test-type test-radiation-output)
                  (is-eq test-type test-image-quality)
                  (is-eq test-type test-collimation)
                  (is-eq test-type test-safety-devices)) err-invalid-input)
    (map-set equipment-tests
      { test-id: test-id }
      {
        equipment-id: equipment-id,
        test-date: block-height,
        test-type: test-type,
        test-results: test-results,
        measured-value: measured-value,
        expected-range-min: expected-range-min,
        expected-range-max: expected-range-max,
        passed: test-passed,
        tester: tx-sender,
        next-test-due: (+ block-height next-test-interval),
        notes: notes
      }
    )
    (map-set equipment-test-history
      { equipment-id: equipment-id, test-id: test-id }
      { recorded: true }
    )
    (var-set test-id-nonce test-id)
    (ok test-id)
  )
)

;; Radiation exposure tracking
(define-public (log-exposure
  (equipment-id uint)
  (subject-id (string-ascii 50))
  (exposure-type uint)
  (radiation-dose uint)
  (exposure-reason (string-ascii 100))
)
  (let
    (
      (exposure-id (+ (var-get exposure-id-nonce) u1))
      (equipment-data (unwrap! (map-get? imaging-equipment { equipment-id: equipment-id }) err-not-found))
      (exceeds-threshold (check-dose-threshold radiation-dose exposure-type))
    )
    (asserts! (is-owner-or-authorized) err-unauthorized)
    (asserts! (or (is-eq exposure-type exposure-patient)
                  (is-eq exposure-type exposure-staff)
                  (is-eq exposure-type exposure-qc)) err-invalid-input)
    (map-set exposure-logs
      { exposure-id: exposure-id }
      {
        equipment-id: equipment-id,
        exposure-date: block-height,
        subject-id: subject-id,
        exposure-type: exposure-type,
        radiation-dose: radiation-dose,
        exposure-reason: exposure-reason,
        recorded-by: tx-sender,
        exceeds-threshold: exceeds-threshold
      }
    )
    (map-set equipment-exposure-history
      { equipment-id: equipment-id, exposure-id: exposure-id }
      { recorded: true }
    )
    ;; Update cumulative staff exposure if applicable
    (if (is-eq exposure-type exposure-staff)
      (let
        (
          (current-year (/ block-height u52560)) ;; Approximate blocks per year
          (current-exposure (get-staff-exposure subject-id current-year))
          (new-total (+ (get total-dose current-exposure) radiation-dose))
        )
        (map-set staff-cumulative-exposure
          { staff-id: subject-id, year: current-year }
          { total-dose: new-total, last-updated: block-height }
        )
      )
      true
    )
    (var-set exposure-id-nonce exposure-id)
    (ok exposure-id)
  )
)

;; Image quality assessment
(define-public (assess-image-quality
  (equipment-id uint)
  (quality-score uint)
  (density-rating uint)
  (contrast-rating uint)
  (sharpness-rating uint)
  (artifacts-identified (string-ascii 200))
  (corrective-action (string-ascii 300))
)
  (let
    (
      (assessment-id (+ (var-get assessment-id-nonce) u1))
      (equipment-data (unwrap! (map-get? imaging-equipment { equipment-id: equipment-id }) err-not-found))
      (overall-passed (>= quality-score quality-acceptable))
    )
    (asserts! (is-owner-or-authorized) err-unauthorized)
    (asserts! (and (>= quality-score quality-unacceptable) (<= quality-score quality-excellent)) err-invalid-input)
    (asserts! (and (>= density-rating quality-unacceptable) (<= density-rating quality-excellent)) err-invalid-input)
    (asserts! (and (>= contrast-rating quality-unacceptable) (<= contrast-rating quality-excellent)) err-invalid-input)
    (asserts! (and (>= sharpness-rating quality-unacceptable) (<= sharpness-rating quality-excellent)) err-invalid-input)
    (map-set quality-assessments
      { assessment-id: assessment-id }
      {
        equipment-id: equipment-id,
        assessment-date: block-height,
        quality-score: quality-score,
        density-rating: density-rating,
        contrast-rating: contrast-rating,
        sharpness-rating: sharpness-rating,
        artifacts-identified: artifacts-identified,
        overall-passed: overall-passed,
        corrective-action: corrective-action,
        assessor: tx-sender
      }
    )
    (var-set assessment-id-nonce assessment-id)
    (ok assessment-id)
  )
)

;; Safety inspections
(define-public (conduct-safety-inspection
  (equipment-id uint)
  (items-checked (string-ascii 300))
  (findings (string-ascii 500))
  (compliance-status bool)
  (follow-up-required bool)
  (follow-up-interval (optional uint))
)
  (let
    (
      (inspection-id (+ (var-get inspection-id-nonce) u1))
      (equipment-data (unwrap! (map-get? imaging-equipment { equipment-id: equipment-id }) err-not-found))
      (follow-up-date (match follow-up-interval
        interval (some (+ block-height interval))
        none
      ))
    )
    (asserts! (is-owner-or-authorized) err-unauthorized)
    (map-set safety-inspections
      { inspection-id: inspection-id }
      {
        equipment-id: equipment-id,
        inspection-date: block-height,
        inspector: tx-sender,
        items-checked: items-checked,
        findings: findings,
        compliance-status: compliance-status,
        follow-up-required: follow-up-required,
        follow-up-date: follow-up-date,
        certification-issued: compliance-status
      }
    )
    ;; Update equipment inspection date and certification
    (map-set imaging-equipment
      { equipment-id: equipment-id }
      (merge equipment-data {
        last-inspection: block-height,
        certification-status: (if compliance-status status-certified status-failed)
      })
    )
    (var-set inspection-id-nonce inspection-id)
    (ok inspection-id)
  )
)

;; Deactivate equipment
(define-public (deactivate-equipment (equipment-id uint))
  (let
    (
      (equipment-data (unwrap! (map-get? imaging-equipment { equipment-id: equipment-id }) err-not-found))
    )
    (asserts! (is-owner-or-authorized) err-unauthorized)
    (ok (map-set imaging-equipment
      { equipment-id: equipment-id }
      (merge equipment-data { is-active: false })
    ))
  )
)

;; Reactivate equipment
(define-public (reactivate-equipment (equipment-id uint))
  (let
    (
      (equipment-data (unwrap! (map-get? imaging-equipment { equipment-id: equipment-id }) err-not-found))
    )
    (asserts! (is-owner-or-authorized) err-unauthorized)
    (asserts! (is-eq (get certification-status equipment-data) status-certified) err-invalid-input)
    (ok (map-set imaging-equipment
      { equipment-id: equipment-id }
      (merge equipment-data { is-active: true })
    ))
  )
)


;; title: radiograph-quality-monitor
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

