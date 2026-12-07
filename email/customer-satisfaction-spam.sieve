######### Sam's Sieve rules for Customer Satisfaction Spam & SEO Spam #########
#
# Runs after Fastmail's generated rules (bottom custom Sieve slot).
#
# Incoming email
#      │
#      ▼
# ┌──────────────┐     ┌─────────────┐
# │ Contact,     │ Yes │ Skip rules  │
# │ allowlisted  │────►│ Normal flow │
# │ or filed?    │     └─────────────┘
# └──────────────┘
#      │ No
#      ▼
# ┌──────────────┐     ┌─────────────┐
# │ Contact form │ Yes │   Trash     │
# │ SEO spam?    │────►│             │
# └──────────────┘     └─────────────┘
#      │ No
#      ▼
# ┌──────────────┐     ┌─────────────┐
# │ Survey       │ Yes │  Move to    │
# │ mechanics?   │────►│ Satisf.Spam │
# │ (any sender) │     │   folder    │
# └──────────────┘     └─────────────┘
#      │ No
#      ▼
# ┌──────────────┐     ┌─────────────┐
# │ Generic      │ Yes │  Move to    │
# │ feedback ask │────►│ Satisf.Spam │
# │ + automated  │     │   folder    │
# │ sender?      │     └─────────────┘
# └──────────────┘
#      │ No
#      ▼
#  Normal flow
#
# Fastmail folder names need the "INBOX." prefix and are case-sensitive.
# A fileinto to a folder that doesn't exist delivers to the Inbox instead.
#
# :contains = substring match, :matches = glob match (* and ?)
# The default comparator is case-insensitive.
# body :text matches the readable text. body :content "text" matches the decoded HTML source (URLs, image names).
###################################################################

# Uncomment if testing this block on its own at https://app.fastmail.com/sievetester
# require ["fileinto", "body", "variables", "mailbox", "special-use", "imap4flags", "vnd.cyrus.jmapquery"];

if not anyof(
    # Sender is in my contacts
    jmapquery "{\"fromAnyContact\":true}",
    # A Fastmail rule above already filed or muted this message
    string :is "${skipinbox}" "Y",
    # Allowlist
    address :matches "From" [
        "*@mantelgroup.com.au",
        "*@lovere.com.au",
        "*@jelliscraig.com.au",
        "*@inertia.net.nz",
        "*@propertyme.com",
        "emma.ranson@hotmail.com",
        "notifications@github.com",
        "root@nas",
        "root@nas*",
        "*@nas"
    ]
) {
    # 1. SEO spam in contact form submissions
    if allof(
        header :contains "To" "contact-form@smcleod.net",
        body :text :contains [
            "Web Visitors Into Leads",
            "lead generation",
            "complimentary 14-day trial",
            "SMS Text With Lead",
            "privacy policy",
            "help with graphic design",
            "help with search engine",
            "get more clicks",
            "SEO",
            "terms & conditions",
            "unsubscribe.aspx",
            "leadgeneration.com"
        ]
    ) {
        addflag "\\Seen";
        fileinto :specialuse "\\Trash" "INBOX.Trash";
        stop;
    }

    # 2. HIGH CONFIDENCE: survey mechanics that normal mail doesn't contain. No sender check.
    if anyof(
        # Survey system markers in headers
        header :contains "Message-ID" [
            "satisfaction-survey",
            "customer-feedback",
            "nps-survey",
            "feedback-request",
            "survey-request",
            "support-feedback",
            "rating-request"
        ],
        header :contains "X-Message-Type" ["survey", "feedback", "nps", "rating"],
        header :contains "X-Feedback-Type" ["survey", "nps", "rating"],

        # Rating widgets and survey links in the HTML source
        body :content "text" :contains [
            "empty-star.png",
            "star-empty.",
            "star-rating.",
            "rating-stars.",
            "/survey?token=",
            "satisfaction-survey?",
            "feedback-form?",
            "nps-survey?"
        ],

        body :text :contains [
            # Rating scales
            "scale of 0 to",
            "scale of 1 to",
            "scale from 0 to",
            "scale from 1 to",
            "scale where 0 means",
            "scale where 1 means",
            "rate from 0",
            "rate from 1",
            "⭐⭐⭐",
            "★★★★★",
            "☆☆☆☆☆",

            # NPS wording
            "net promoter score",
            "how likely would you be to recommend",
            "how likely are you to recommend",
            "10 means extremely likely",
            "5 means extremely likely",
            "1 means not at all likely",
            "0 means not at all likely",

            # Explicit rate/survey calls to action
            "click a star to rate",
            "click the stars to rate",
            "please select a rating",
            "click here to respond to the survey",
            "click here to take the survey",
            "tap to rate your",
            "rate by clicking",
            "click here to rate",
            "click to rate your",
            "how would you rate the help"
        ]
    ) {
        fileinto :create "INBOX.Customer Satisfaction Spam";
        stop;
    }

    # 3. LOWER CONFIDENCE: generic feedback wording, only from automated senders
    if allof(
        # Automated sender
        anyof(
            header :contains "From" [
                "noreply@",
                "no-reply@",
                "no.reply@",
                "no_reply@",
                "donotreply@",
                "do-not-reply@",
                "auto-reply@",
                "auto.reply@",
                "feedback@",
                "survey@",
                "surveys@",
                "reviews@",
                "ratings@",
                "satisfaction@"
            ],
            header :contains "Return-Path" ["auto-reply", "auto.reply"],
            header :contains "Auto-Submitted" ["auto-generated", "auto-replied"],
            header :contains "X-Auto-Response-Suppress" "OOF",
            header :contains ["X-Autogenerated", "X-Autorespond"] "yes"
        ),

        # Feedback request wording
        anyof(
            header :contains "Subject" [
                "rate your",
                "tell us about your",
                "how was your",
                "quick survey",
                "brief survey",
                "your opinion matters",
                "we value your feedback",
                "your feedback is important",
                "how did we do"
            ],
            body :text :contains [
                "rate your experience",
                "rate your purchase",
                "your feedback is important",
                "we'd love to hear from you",
                "we'd love to hear your feedback",
                "how would you rate",
                "star rating",
                "would you recommend",
                "tell us how we did",
                "help us improve",
                "take a moment to",
                "share your thoughts",
                "leave a review",
                "write a review"
            ]
        ),

        # Not a person writing, and not a bill
        not body :text :contains [
            "I noticed",
            "I'm reaching out",
            "I am reaching out",
            "I saw that",
            "Hey did you",
            "Quick question",
            "I was wondering if",
            "overdue",
            "unpaid",
            "FYI",
            "Yo,"
        ]
    ) {
        fileinto :create "INBOX.Customer Satisfaction Spam";
        stop;
    }
}
