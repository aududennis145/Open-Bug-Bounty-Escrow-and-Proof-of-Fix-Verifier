(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_BOUNTY_NOT_FOUND (err u101))
(define-constant ERR_BOUNTY_ALREADY_EXISTS (err u102))
(define-constant ERR_INSUFFICIENT_FUNDS (err u103))
(define-constant ERR_BOUNTY_EXPIRED (err u104))
(define-constant ERR_BOUNTY_ALREADY_CLAIMED (err u105))
(define-constant ERR_NOT_VERIFIER (err u106))
(define-constant ERR_ALREADY_VERIFIED (err u107))
(define-constant ERR_SUBMISSION_NOT_FOUND (err u108))
(define-constant ERR_BOUNTY_NOT_VERIFIED (err u109))

(define-constant ERR_INVALID_TIER_CONFIG (err u110))
(define-constant ERR_TIER_ALREADY_ASSIGNED (err u111))
(define-constant ERR_NO_TIER_ASSIGNMENT (err u112))
(define-constant ERR_TIER_BOUNTY_ACTIVE (err u113))

(define-constant CONTRACT_OWNER tx-sender)

(define-map bounties
    { bounty-id: uint }
    {
        creator: principal,
        amount: uint,
        title: (string-ascii 100),
        description: (string-ascii 500),
        expiry: uint,
        verifiers: (list 5 principal),
        is-claimed: bool,
        winner: (optional principal)
    }
)

(define-map submissions
    { bounty-id: uint, submitter: principal }
    {
        fix-hash: (string-ascii 64),
        submission-time: uint,
        verifications: uint,
        verified-by: (list 5 principal)
    }
)

(define-map verifier-permissions
    { verifier: principal }
    { is-active: bool }
)

(define-data-var next-bounty-id uint u1)

(define-public (create-bounty (title (string-ascii 100)) (description (string-ascii 500)) (expiry-blocks uint) (verifiers (list 5 principal)))
    (let
        (
            (bounty-id (var-get next-bounty-id))
            (expiry-height (+ stacks-block-height expiry-blocks))
        )
        (asserts! (> (stx-get-balance tx-sender) u0) ERR_INSUFFICIENT_FUNDS)
        (try! (stx-transfer? (stx-get-balance tx-sender) tx-sender (as-contract tx-sender)))
        (map-set bounties
            { bounty-id: bounty-id }
            {
                creator: tx-sender,
                amount: (stx-get-balance tx-sender),
                title: title,
                description: description,
                expiry: expiry-height,
                verifiers: verifiers,
                is-claimed: false,
                winner: none
            }
        )
        (var-set next-bounty-id (+ bounty-id u1))
        (ok bounty-id)
    )
)

(define-public (fund-bounty (bounty-id uint) (amount uint))
    (let
        (
            (bounty-data (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR_BOUNTY_NOT_FOUND))
        )
        (asserts! (>= stacks-block-height (get expiry bounty-data)) ERR_BOUNTY_EXPIRED)
        (asserts! (not (get is-claimed bounty-data)) ERR_BOUNTY_ALREADY_CLAIMED)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (map-set bounties
            { bounty-id: bounty-id }
            (merge bounty-data { amount: (+ (get amount bounty-data) amount) })
        )
        (ok true)
    )
)

(define-public (submit-fix (bounty-id uint) (fix-hash (string-ascii 64)))
    (let
        (
            (bounty-data (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR_BOUNTY_NOT_FOUND))
        )
        (asserts! (< stacks-block-height (get expiry bounty-data)) ERR_BOUNTY_EXPIRED)
        (asserts! (not (get is-claimed bounty-data)) ERR_BOUNTY_ALREADY_CLAIMED)
        (map-set submissions
            { bounty-id: bounty-id, submitter: tx-sender }
            {
                fix-hash: fix-hash,
                submission-time: stacks-block-height,
                verifications: u0,
                verified-by: (list)
            }
        )
        (ok true)
    )
)

(define-public (verify-fix (bounty-id uint) (submitter principal))
    (let
        (
            (bounty-data (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR_BOUNTY_NOT_FOUND))
            (submission-data (unwrap! (map-get? submissions { bounty-id: bounty-id, submitter: submitter }) ERR_SUBMISSION_NOT_FOUND))
            (verifiers (get verifiers bounty-data))
        )
        (asserts! (is-some (index-of verifiers tx-sender)) ERR_NOT_VERIFIER)
        (asserts! (is-none (index-of (get verified-by submission-data) tx-sender)) ERR_ALREADY_VERIFIED)
        (let
            (
                (new-verified-by (unwrap! (as-max-len? (append (get verified-by submission-data) tx-sender) u5) ERR_ALREADY_VERIFIED))
                (new-verifications (+ (get verifications submission-data) u1))
            )
            (map-set submissions
                { bounty-id: bounty-id, submitter: submitter }
                (merge submission-data 
                    { 
                        verifications: new-verifications,
                        verified-by: new-verified-by
                    }
                )
            )
            (ok new-verifications)
        )
    )
)

(define-public (claim-bounty (bounty-id uint))
    (let
        (
            (bounty-data (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR_BOUNTY_NOT_FOUND))
            (submission-data (unwrap! (map-get? submissions { bounty-id: bounty-id, submitter: tx-sender }) ERR_SUBMISSION_NOT_FOUND))
            (required-verifications (/ (len (get verifiers bounty-data)) u2))
        )
        (asserts! (< stacks-block-height (get expiry bounty-data)) ERR_BOUNTY_EXPIRED)
        (asserts! (not (get is-claimed bounty-data)) ERR_BOUNTY_ALREADY_CLAIMED)
        (asserts! (>= (get verifications submission-data) (+ required-verifications u1)) ERR_BOUNTY_NOT_VERIFIED)
        (try! (as-contract (stx-transfer? (get amount bounty-data) tx-sender tx-sender)))
        (map-set bounties
            { bounty-id: bounty-id }
            (merge bounty-data { is-claimed: true, winner: (some tx-sender) })
        )
        (ok (get amount bounty-data))
    )
)

(define-public (refund-expired-bounty (bounty-id uint))
    (let
        (
            (bounty-data (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR_BOUNTY_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (get creator bounty-data)) ERR_UNAUTHORIZED)
        (asserts! (>= stacks-block-height (get expiry bounty-data)) ERR_BOUNTY_EXPIRED)
        (asserts! (not (get is-claimed bounty-data)) ERR_BOUNTY_ALREADY_CLAIMED)
        (try! (as-contract (stx-transfer? (get amount bounty-data) tx-sender (get creator bounty-data))))
        (map-set bounties
            { bounty-id: bounty-id }
            (merge bounty-data { is-claimed: true })
        )
        (ok (get amount bounty-data))
    )
)

(define-read-only (get-bounty (bounty-id uint))
    (map-get? bounties { bounty-id: bounty-id })
)

(define-read-only (get-submission (bounty-id uint) (submitter principal))
    (map-get? submissions { bounty-id: bounty-id, submitter: submitter })
)

(define-read-only (get-next-bounty-id)
    (var-get next-bounty-id)
)

(define-read-only (get-contract-balance)
    (stx-get-balance (as-contract tx-sender))
)


(define-map hunter-reputation
    { hunter: principal }
    {
        total-submissions: uint,
        successful-claims: uint,
        total-earned: uint,
        reputation-score: uint,
        last-activity: uint
    }
)

(define-map verifier-reputation
    { verifier: principal }
    {
        total-verifications: uint,
        accurate-verifications: uint,
        reputation-score: uint,
        last-activity: uint
    }
)

(define-map achievements
    { user: principal }
    { badges: (list 10 (string-ascii 20)) }
)

(define-private (update-hunter-reputation (hunter principal) (amount uint) (is-claim bool))
    (let
        (
            (current-rep (default-to 
                { total-submissions: u0, successful-claims: u0, total-earned: u0, reputation-score: u0, last-activity: u0 }
                (map-get? hunter-reputation { hunter: hunter })))
            (new-submissions (if is-claim (get total-submissions current-rep) (+ (get total-submissions current-rep) u1)))
            (new-claims (if is-claim (+ (get successful-claims current-rep) u1) (get successful-claims current-rep)))
            (new-earned (if is-claim (+ (get total-earned current-rep) amount) (get total-earned current-rep)))
            (new-score (if (> new-submissions u0) (/ (* new-claims u100) new-submissions) u0))
        )
        (map-set hunter-reputation
            { hunter: hunter }
            {
                total-submissions: new-submissions,
                successful-claims: new-claims,
                total-earned: new-earned,
                reputation-score: new-score,
                last-activity: stacks-block-height
            }
        )
        (check-and-award-badges hunter new-claims new-earned)
    )
)

(define-private (check-and-award-badges (user principal) (claims uint) (earned uint))
    (let
        (
            (current-badges (default-to { badges: (list) } (map-get? achievements { user: user })))
            (new-badges (get badges current-badges))
        )
        (map-set achievements { user: user } { badges: new-badges })
        true
    )
)

(define-public (record-submission-reputation (bounty-id uint))
    (begin
        (update-hunter-reputation tx-sender u0 false)
        (ok true)
    )
)

(define-public (record-claim-reputation (bounty-id uint) (amount uint))
    (begin
        (update-hunter-reputation tx-sender amount true)
        (ok true)
    )
)

(define-read-only (get-hunter-reputation (hunter principal))
    (map-get? hunter-reputation { hunter: hunter })
)

(define-read-only (get-verifier-reputation (verifier principal))
    (map-get? verifier-reputation { verifier: verifier })
)

(define-read-only (get-user-achievements (user principal))
    (map-get? achievements { user: user })
)

(define-read-only (calculate-reputation-rank (user principal))
    (let
        (
            (rep-data (map-get? hunter-reputation { hunter: user }))
        )
        (match rep-data
            data (get reputation-score data)
            u0
        )
    )
)

(define-map tier-bounties
    { bounty-id: uint }
    {
        tier-percentages: (list 5 uint),
        max-winners: uint,
        is-tier-enabled: bool,
        tier-claims-finalized: bool
    }
)

(define-map tier-assignments
    { bounty-id: uint, tier: uint }
    {
        winner: principal,
        assigned-by: principal,
        verification-count: uint
    }
)

(define-public (enable-tier-bounty (bounty-id uint) (tier-percentages (list 5 uint)))
    (let
        (
            (bounty-data (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR_BOUNTY_NOT_FOUND))
            (total-percentage (fold + tier-percentages u0))
        )
        (asserts! (is-eq tx-sender (get creator bounty-data)) ERR_UNAUTHORIZED)
        (asserts! (is-eq total-percentage u100) ERR_INVALID_TIER_CONFIG)
        (asserts! (not (get is-claimed bounty-data)) ERR_BOUNTY_ALREADY_CLAIMED)
        (map-set tier-bounties
            { bounty-id: bounty-id }
            {
                tier-percentages: tier-percentages,
                max-winners: (len tier-percentages),
                is-tier-enabled: true,
                tier-claims-finalized: false
            }
        )
        (ok true)
    )
)

(define-public (assign-tier (bounty-id uint) (tier uint) (winner principal))
    (let
        (
            (bounty-data (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR_BOUNTY_NOT_FOUND))
            (tier-data (unwrap! (map-get? tier-bounties { bounty-id: bounty-id }) ERR_NO_TIER_ASSIGNMENT))
            (submission-data (unwrap! (map-get? submissions { bounty-id: bounty-id, submitter: winner }) ERR_SUBMISSION_NOT_FOUND))
        )
        (asserts! (is-some (index-of (get verifiers bounty-data) tx-sender)) ERR_NOT_VERIFIER)
        (asserts! (get is-tier-enabled tier-data) ERR_NO_TIER_ASSIGNMENT)
        (asserts! (is-none (map-get? tier-assignments { bounty-id: bounty-id, tier: tier })) ERR_TIER_ALREADY_ASSIGNED)
        (map-set tier-assignments
            { bounty-id: bounty-id, tier: tier }
            {
                winner: winner,
                assigned-by: tx-sender,
                verification-count: (get verifications submission-data)
            }
        )
        (ok true)
    )
)

(define-public (claim-tier-reward (bounty-id uint) (tier uint))
    (let
        (
            (bounty-data (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR_BOUNTY_NOT_FOUND))
            (tier-data (unwrap! (map-get? tier-bounties { bounty-id: bounty-id }) ERR_NO_TIER_ASSIGNMENT))
            (assignment (unwrap! (map-get? tier-assignments { bounty-id: bounty-id, tier: tier }) ERR_NO_TIER_ASSIGNMENT))
            (tier-list (get tier-percentages tier-data))
            (tier-percentage (unwrap! (element-at tier-list tier) ERR_INVALID_TIER_CONFIG))
            (reward-amount (/ (* (get amount bounty-data) tier-percentage) u100))
        )
        (asserts! (is-eq tx-sender (get winner assignment)) ERR_UNAUTHORIZED)
        (asserts! (get is-tier-enabled tier-data) ERR_NO_TIER_ASSIGNMENT)
        (try! (as-contract (stx-transfer? reward-amount tx-sender tx-sender)))
        (ok reward-amount)
    )
)