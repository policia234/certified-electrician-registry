;; title: certified_electrician_registry
;; version: 1.0.0
;; summary: Smart contract for Certified Electrician Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u403)
(define-constant ERR-ALREADY-REGISTERED u409)
(define-constant ERR-INVALID-LICENSE u400)
(define-constant ERR-EXPIRED u401)

(define-constant CONTRACT-OWNER tx-sender)
(define-constant LICENSE-VALIDITY-BLOCKS u262800)

(define-map electricians
  { electrician-id: principal }
  {
    name: (string-ascii 100),
    license-number: (string-ascii 50),
    specialty: (string-ascii 100),
    registered-at: uint,
    expires-at: uint,
    active: bool
  }
)

(define-map license-lookup
  { license-number: (string-ascii 50) }
  { electrician-id: principal }
)

(define-data-var total-registered uint u0)

(define-public (register-electrician (name (string-ascii 100)) (license-number (string-ascii 50)) (specialty (string-ascii 100)))
  (let ((electrician-id tx-sender))
    (asserts! (is-none (map-get? electricians { electrician-id: electrician-id })) (err ERR-ALREADY-REGISTERED))
    (asserts! (> (len license-number) u0) (err ERR-INVALID-LICENSE))
    (map-set electricians
      { electrician-id: electrician-id }
      {
        name: name,
        license-number: license-number,
        specialty: specialty,
        registered-at: burn-block-height,
        expires-at: (+ burn-block-height LICENSE-VALIDITY-BLOCKS),
        active: true
      }
    )
    (map-set license-lookup
      { license-number: license-number }
      { electrician-id: electrician-id }
    )
    (var-set total-registered (+ (var-get total-registered) u1))
    (ok electrician-id)
  )
)

(define-public (renew-license (electrician-id principal))
  (begin
    (asserts! (is-eq tx-sender electrician-id) (err ERR-UNAUTHORIZED))
    (let ((electrician (map-get? electricians { electrician-id: electrician-id })))
      (asserts! (is-some electrician) (err ERR-NOT-FOUND))
      (match electrician
        electrician-data
        (begin
          (map-set electricians
            { electrician-id: electrician-id }
            (merge electrician-data { expires-at: (+ burn-block-height LICENSE-VALIDITY-BLOCKS), active: true })
          )
          (ok true)
        )
        (err ERR-NOT-FOUND)
      )
    )
  )
)

(define-public (revoke-license (electrician-id principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (let ((electrician (map-get? electricians { electrician-id: electrician-id })))
      (asserts! (is-some electrician) (err ERR-NOT-FOUND))
      (match electrician
        electrician-data
        (begin
          (map-set electricians
            { electrician-id: electrician-id }
            (merge electrician-data { active: false })
          )
          (ok true)
        )
        (err ERR-NOT-FOUND)
      )
    )
  )
)

(define-read-only (get-electrician (electrician-id principal))
  (map-get? electricians { electrician-id: electrician-id })
)

(define-read-only (is-licensed (electrician-id principal))
  (match (map-get? electricians { electrician-id: electrician-id })
    electrician-data
    (and
      (get active electrician-data)
      (< burn-block-height (get expires-at electrician-data))
    )
    false
  )
)

(define-read-only (get-total-registered)
  (ok (var-get total-registered))
)

(define-public (lookup-by-license (license-number (string-ascii 50)))
  (match (map-get? license-lookup { license-number: license-number })
    lookup-data
    (ok (get electrician-id lookup-data))
    (err ERR-NOT-FOUND)
  )
)
