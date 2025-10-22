;; Project Tracker Contract
;; Custom banking software development platform for tracking projects and deployments

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))

;; Data Variables
(define-data-var project-nonce uint u0)
(define-data-var deployment-nonce uint u0)

;; Data Maps
(define-map projects
    { project-id: uint }
    {
        client: principal,
        project-name: (string-ascii 100),
        requirements-hash: (string-ascii 64),
        development-status: (string-ascii 20),
        testing-status: (string-ascii 20),
        created-at: uint,
        updated-at: uint
    }
)

(define-map deployments
    { deployment-id: uint }
    {
        project-id: uint,
        environment: (string-ascii 20),
        version: (string-ascii 20),
        deployed-at: uint,
        deployed-by: principal
    }
)

(define-map client-projects
    { client: principal }
    { project-count: uint, active-count: uint }
)

;; Public Functions

(define-public (create-project (client principal) (project-name (string-ascii 100)) (requirements-hash (string-ascii 64)))
    (let
        (
            (project-id (var-get project-nonce))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set projects
            { project-id: project-id }
            {
                client: client,
                project-name: project-name,
                requirements-hash: requirements-hash,
                development-status: "planning",
                testing-status: "pending",
                created-at: burn-block-height,
                updated-at: burn-block-height
            }
        )
        (let
            (
                (client-stats (default-to 
                    { project-count: u0, active-count: u0 }
                    (map-get? client-projects { client: client })
                ))
            )
            (map-set client-projects
                { client: client }
                {
                    project-count: (+ (get project-count client-stats) u1),
                    active-count: (+ (get active-count client-stats) u1)
                }
            )
        )
        (var-set project-nonce (+ project-id u1))
        (ok project-id)
    )
)

(define-public (update-development-status (project-id uint) (new-status (string-ascii 20)))
    (let
        (
            (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set projects
            { project-id: project-id }
            (merge project { development-status: new-status, updated-at: burn-block-height })
        )
        (ok true)
    )
)

(define-public (update-testing-status (project-id uint) (new-status (string-ascii 20)))
    (let
        (
            (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set projects
            { project-id: project-id }
            (merge project { testing-status: new-status, updated-at: burn-block-height })
        )
        (ok true)
    )
)

(define-public (record-deployment (project-id uint) (environment (string-ascii 20)) (version (string-ascii 20)))
    (let
        (
            (deployment-id (var-get deployment-nonce))
            (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-eq (get development-status project) "completed") err-invalid-status)
        (asserts! (is-eq (get testing-status project) "passed") err-invalid-status)
        (map-set deployments
            { deployment-id: deployment-id }
            {
                project-id: project-id,
                environment: environment,
                version: version,
                deployed-at: burn-block-height,
                deployed-by: tx-sender
            }
        )
        (var-set deployment-nonce (+ deployment-id u1))
        (ok deployment-id)
    )
)

(define-public (close-project (project-id uint))
    (let
        (
            (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
            (client (get client project))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (let
            (
                (client-stats (unwrap! (map-get? client-projects { client: client }) err-not-found))
            )
            (map-set client-projects
                { client: client }
                (merge client-stats {
                    active-count: (- (get active-count client-stats) u1)
                })
            )
        )
        (ok true)
    )
)

;; Read-only Functions

(define-read-only (get-project (project-id uint))
    (ok (map-get? projects { project-id: project-id }))
)

(define-read-only (get-deployment (deployment-id uint))
    (ok (map-get? deployments { deployment-id: deployment-id }))
)

(define-read-only (get-client-stats (client principal))
    (ok (map-get? client-projects { client: client }))
)

(define-read-only (get-total-projects)
    (ok (var-get project-nonce))
)

(define-read-only (get-total-deployments)
    (ok (var-get deployment-nonce))
)

