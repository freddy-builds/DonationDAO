;; DonationDAO - Charitable Donation Voting Protocol
;; Enables community-driven cause allocation with transparent fund routing and impact tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-voting-closed (err u105))
(define-constant err-voting-active (err u106))
(define-constant err-already-voted (err u107))
(define-constant err-insufficient-funds (err u108))
(define-constant err-invalid-oracle (err u109))

;; Data Variables
(define-data-var next-cause-id uint u0)
(define-data-var next-impact-report-id uint u0)
(define-data-var voting-period uint u1440) ;; ~10 days in blocks (144 blocks/day)
(define-data-var min-votes-required uint u10)

;; Data Maps

;; Charitable causes that can receive donations
(define-map causes
    uint
    {
        name: (string-ascii 50),
        description: (string-ascii 500),
        recipient: principal,
        created-by: principal,
        created-at: uint,
        total-raised: uint,
        is-active: bool
    }
)

;; Voting rounds for cause funding allocation
(define-map voting-rounds
    uint
    {
        start-block: uint,
        end-block: uint,
        total-votes: uint,
        total-amount: uint,
        is-finalized: bool
    }
)

;; Individual votes in a voting round
(define-map votes
    { round-id: uint, voter: principal, cause-id: uint }
    { amount: uint, block-height: uint }
)

;; Track if a voter has voted in a specific round
(define-map voter-participation
    { round-id: uint, voter: principal }
    bool
)

;; Vote tallies per cause per round
(define-map cause-votes
    { round-id: uint, cause-id: uint }
    { vote-count: uint, total-amount: uint }
)

;; Impact reports submitted by oracles
(define-map impact-reports
    uint
    {
        cause-id: uint,
        oracle: principal,
        report-hash: (buff 32),
        metrics: (string-ascii 500),
        timestamp: uint,
        verified: bool
    }
)

;; Authorized oracles for impact tracking
(define-map authorized-oracles
    principal
    bool
)

;; Donation tracking for transparency
(define-map donations
    { donor: principal, cause-id: uint }
    uint
)

;; Public Functions

;; Create a new charitable cause
(define-public (create-cause (name (string-ascii 50)) (description (string-ascii 500)) (recipient principal))
    (let
        (
            (cause-id (var-get next-cause-id))
        )
        (asserts! (> (len name) u0) err-invalid-amount)
        (map-set causes cause-id {
            name: name,
            description: description,
            recipient: recipient,
            created-by: tx-sender,
            created-at: stacks-block-height,
            total-raised: u0,
            is-active: true
        })
        (var-set next-cause-id (+ cause-id u1))
        (ok cause-id)
    )
)

;; Deactivate a cause (only by creator or contract owner)
(define-public (deactivate-cause (cause-id uint))
    (let
        (
            (cause (unwrap! (map-get? causes cause-id) err-not-found))
        )
        (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get created-by cause))) err-unauthorized)
        (map-set causes cause-id (merge cause { is-active: false }))
        (ok true)
    )
)

;; Start a new voting round
(define-public (start-voting-round (round-id uint))
    (let
        (
            (end-block (+ stacks-block-height (var-get voting-period)))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-none (map-get? voting-rounds round-id)) err-already-exists)
        (map-set voting-rounds round-id {
            start-block: stacks-block-height,
            end-block: end-block,
            total-votes: u0,
            total-amount: u0,
            is-finalized: false
        })
        (ok true)
    )
)

;; Vote for a cause in a voting round (with STX backing the vote)
(define-public (vote-for-cause (round-id uint) (cause-id uint) (amount uint))
    (let
        (
            (round (unwrap! (map-get? voting-rounds round-id) err-not-found))
            (cause (unwrap! (map-get? causes cause-id) err-not-found))
            (current-tally (default-to { vote-count: u0, total-amount: u0 }
                (map-get? cause-votes { round-id: round-id, cause-id: cause-id })))
        )
        ;; Validations
        (asserts! (get is-active cause) err-not-found)
        (asserts! (>= stacks-block-height (get start-block round)) err-voting-closed)
        (asserts! (<= stacks-block-height (get end-block round)) err-voting-closed)
        (asserts! (is-none (map-get? voter-participation { round-id: round-id, voter: tx-sender })) err-already-voted)
        (asserts! (> amount u0) err-invalid-amount)

        ;; Transfer STX to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Record vote
        (map-set votes
            { round-id: round-id, voter: tx-sender, cause-id: cause-id }
            { amount: amount, block-height: stacks-block-height })

        ;; Mark voter as participated
        (map-set voter-participation { round-id: round-id, voter: tx-sender } true)

        ;; Update cause vote tally
        (map-set cause-votes
            { round-id: round-id, cause-id: cause-id }
            {
                vote-count: (+ (get vote-count current-tally) u1),
                total-amount: (+ (get total-amount current-tally) amount)
            })

        ;; Update round totals
        (map-set voting-rounds round-id
            (merge round {
                total-votes: (+ (get total-votes round) u1),
                total-amount: (+ (get total-amount round) amount)
            }))

        (ok true)
    )
)

;; Finalize voting round and distribute funds to winning cause(s)
(define-public (finalize-round (round-id uint) (winning-cause-id uint))
    (let
        (
            (round (unwrap! (map-get? voting-rounds round-id) err-not-found))
            (cause (unwrap! (map-get? causes winning-cause-id) err-not-found))
            (cause-tally (unwrap! (map-get? cause-votes { round-id: round-id, cause-id: winning-cause-id }) err-not-found))
            (total-funds (get total-amount round))
        )
        ;; Validations
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> stacks-block-height (get end-block round)) err-voting-active)
        (asserts! (not (get is-finalized round)) err-already-exists)
        (asserts! (>= (get vote-count cause-tally) (var-get min-votes-required)) err-invalid-amount)

        ;; Mark round as finalized
        (map-set voting-rounds round-id (merge round { is-finalized: true }))

        ;; Transfer funds to winning cause
        (try! (as-contract (stx-transfer? total-funds tx-sender (get recipient cause))))

        ;; Update cause total raised
        (map-set causes winning-cause-id
            (merge cause { total-raised: (+ (get total-raised cause) total-funds) }))

        ;; Update donation tracking
        (map-set donations
            { donor: (as-contract tx-sender), cause-id: winning-cause-id }
            (+ (default-to u0 (map-get? donations { donor: (as-contract tx-sender), cause-id: winning-cause-id })) total-funds))

        (ok total-funds)
    )
)

;; Direct donation to a cause (outside of voting)
(define-public (donate-to-cause (cause-id uint) (amount uint))
    (let
        (
            (cause (unwrap! (map-get? causes cause-id) err-not-found))
        )
        (asserts! (get is-active cause) err-not-found)
        (asserts! (> amount u0) err-invalid-amount)

        ;; Transfer STX to cause recipient
        (try! (stx-transfer? amount tx-sender (get recipient cause)))

        ;; Update cause total raised
        (map-set causes cause-id
            (merge cause { total-raised: (+ (get total-raised cause) amount) }))

        ;; Update donation tracking
        (map-set donations
            { donor: tx-sender, cause-id: cause-id }
            (+ (default-to u0 (map-get? donations { donor: tx-sender, cause-id: cause-id })) amount))

        (ok true)
    )
)

;; Authorize an oracle for impact reporting
(define-public (authorize-oracle (oracle principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set authorized-oracles oracle true)
        (ok true)
    )
)

;; Revoke oracle authorization
(define-public (revoke-oracle (oracle principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-delete authorized-oracles oracle)
        (ok true)
    )
)

;; Submit an impact report (oracles only)
(define-public (submit-impact-report
    (cause-id uint)
    (report-hash (buff 32))
    (metrics (string-ascii 500)))
    (let
        (
            (report-id (var-get next-impact-report-id))
        )
        (asserts! (default-to false (map-get? authorized-oracles tx-sender)) err-invalid-oracle)
        (asserts! (is-some (map-get? causes cause-id)) err-not-found)

        (map-set impact-reports report-id {
            cause-id: cause-id,
            oracle: tx-sender,
            report-hash: report-hash,
            metrics: metrics,
            timestamp: stacks-block-height,
            verified: false
        })

        (var-set next-impact-report-id (+ report-id u1))
        (ok report-id)
    )
)

;; Verify an impact report (contract owner)
(define-public (verify-impact-report (report-id uint))
    (let
        (
            (report (unwrap! (map-get? impact-reports report-id) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set impact-reports report-id (merge report { verified: true }))
        (ok true)
    )
)

;; Update voting period (contract owner)
(define-public (set-voting-period (new-period uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set voting-period new-period)
        (ok true)
    )
)

;; Update minimum votes required (contract owner)
(define-public (set-min-votes-required (new-min uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set min-votes-required new-min)
        (ok true)
    )
)

;; Read-only functions

;; Get cause details
(define-read-only (get-cause (cause-id uint))
    (map-get? causes cause-id)
)

;; Get voting round details
(define-read-only (get-voting-round (round-id uint))
    (map-get? voting-rounds round-id)
)

;; Get vote details
(define-read-only (get-vote (round-id uint) (voter principal) (cause-id uint))
    (map-get? votes { round-id: round-id, voter: voter, cause-id: cause-id })
)

;; Get cause votes in a round
(define-read-only (get-cause-votes (round-id uint) (cause-id uint))
    (map-get? cause-votes { round-id: round-id, cause-id: cause-id })
)

;; Check if voter participated in round
(define-read-only (has-voted (round-id uint) (voter principal))
    (default-to false (map-get? voter-participation { round-id: round-id, voter: voter }))
)

;; Get impact report
(define-read-only (get-impact-report (report-id uint))
    (map-get? impact-reports report-id)
)

;; Check if oracle is authorized
(define-read-only (is-authorized-oracle (oracle principal))
    (default-to false (map-get? authorized-oracles oracle))
)

;; Get total donations by donor to a cause
(define-read-only (get-donations (donor principal) (cause-id uint))
    (default-to u0 (map-get? donations { donor: donor, cause-id: cause-id }))
)

;; Get contract owner
(define-read-only (get-contract-owner)
    contract-owner
)

;; Get voting period
(define-read-only (get-voting-period)
    (var-get voting-period)
)

;; Get minimum votes required
(define-read-only (get-min-votes-required)
    (var-get min-votes-required)
)

;; Get next cause ID
(define-read-only (get-next-cause-id)
    (var-get next-cause-id)
)

;; Get next impact report ID
(define-read-only (get-next-impact-report-id)
    (var-get next-impact-report-id)
)
