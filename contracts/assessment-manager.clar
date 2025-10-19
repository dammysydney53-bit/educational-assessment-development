;; Educational Assessment Management Contract
;; Handles test creation, item banking, psychometric analysis, and validation services

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-assessment (err u101))
(define-constant err-unauthorized-access (err u102))
(define-constant err-assessment-not-found (err u103))
(define-constant err-invalid-item (err u104))

;; Data Variables
(define-data-var assessment-counter uint u0)
(define-data-var item-counter uint u0)

;; Data Maps
(define-map assessments
    { assessment-id: uint }
    {
        creator: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        total-items: uint,
        difficulty-level: uint,
        status: (string-ascii 20),
        created-at: uint,
        validation-score: uint
    }
)

(define-map assessment-items
    { item-id: uint }
    {
        assessment-id: uint,
        question-text: (string-ascii 500),
        item-type: (string-ascii 20),
        difficulty-rating: uint,
        discrimination-index: uint,
        correct-answer: (string-ascii 10),
        psychometric-params: { a: uint, b: uint, c: uint }
    }
)

(define-map user-permissions
    { user: principal, assessment-id: uint }
    { permission-level: (string-ascii 20) }
)

(define-map validation-results
    { assessment-id: uint }
    {
        reliability-coefficient: uint,
        validity-score: uint,
        standard-error: uint,
        sample-size: uint,
        validation-date: uint
    }
)

;; Public Functions
(define-public (create-assessment (title (string-ascii 100)) (description (string-ascii 500)) (difficulty-level uint))
    (let
        (
            (assessment-id (+ (var-get assessment-counter) u1))
        )
        (map-set assessments
            { assessment-id: assessment-id }
            {
                creator: tx-sender,
                title: title,
                description: description,
                total-items: u0,
                difficulty-level: difficulty-level,
                status: "draft",
                created-at: stacks-block-height,
                validation-score: u0
            }
        )
        
        ;; Grant creator full permissions
        (map-set user-permissions
            { user: tx-sender, assessment-id: assessment-id }
            { permission-level: "full" }
        )
        
        (var-set assessment-counter assessment-id)
        (ok assessment-id)
    )
)

(define-public (add-assessment-item (assessment-id uint) (question-text (string-ascii 500)) 
                                   (item-type (string-ascii 20)) (difficulty-rating uint) 
                                   (correct-answer (string-ascii 10)))
    (let
        (
            (assessment (unwrap! (map-get? assessments { assessment-id: assessment-id }) err-assessment-not-found))
            (item-id (+ (var-get item-counter) u1))
            (user-perm (map-get? user-permissions { user: tx-sender, assessment-id: assessment-id }))
        )
        (asserts! (or (is-eq (get creator assessment) tx-sender)
                     (is-some user-perm)) err-unauthorized-access)
        
        ;; Add item to item bank
        (map-set assessment-items
            { item-id: item-id }
            {
                assessment-id: assessment-id,
                question-text: question-text,
                item-type: item-type,
                difficulty-rating: difficulty-rating,
                discrimination-index: u0,
                correct-answer: correct-answer,
                psychometric-params: { a: u100, b: u0, c: u25 }
            }
        )
        
        ;; Update assessment total items
        (map-set assessments
            { assessment-id: assessment-id }
            (merge assessment { total-items: (+ (get total-items assessment) u1) })
        )
        
        (var-set item-counter item-id)
        (ok item-id)
    )
)

(define-public (validate-assessment (assessment-id uint) (reliability-coefficient uint) 
                                   (validity-score uint) (sample-size uint))
    (let
        (
            (assessment (unwrap! (map-get? assessments { assessment-id: assessment-id }) err-assessment-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        ;; Store validation results
        (map-set validation-results
            { assessment-id: assessment-id }
            {
                reliability-coefficient: reliability-coefficient,
                validity-score: validity-score,
                standard-error: (/ u100 sample-size),
                sample-size: sample-size,
                validation-date: stacks-block-height
            }
        )
        
        ;; Update assessment status and validation score
        (map-set assessments
            { assessment-id: assessment-id }
            (merge assessment { 
                status: "validated",
                validation-score: validity-score
            })
        )
        
        (ok validity-score)
    )
)

(define-public (grant-assessment-access (assessment-id uint) (user principal) (permission-level (string-ascii 20)))
    (let
        (
            (assessment (unwrap! (map-get? assessments { assessment-id: assessment-id }) err-assessment-not-found))
        )
        (asserts! (is-eq (get creator assessment) tx-sender) err-unauthorized-access)
        
        (map-set user-permissions
            { user: user, assessment-id: assessment-id }
            { permission-level: permission-level }
        )
        
        (ok true)
    )
)

;; Read-only Functions
(define-read-only (get-assessment (assessment-id uint))
    (map-get? assessments { assessment-id: assessment-id })
)

(define-read-only (get-assessment-item (item-id uint))
    (map-get? assessment-items { item-id: item-id })
)

(define-read-only (get-validation-results (assessment-id uint))
    (map-get? validation-results { assessment-id: assessment-id })
)

(define-read-only (get-user-permission (user principal) (assessment-id uint))
    (map-get? user-permissions { user: user, assessment-id: assessment-id })
)

(define-read-only (get-assessment-counter)
    (var-get assessment-counter)
)

(define-read-only (get-item-counter)
    (var-get item-counter)
)
