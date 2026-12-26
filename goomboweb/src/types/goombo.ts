// Mirrors goombobackend/backend/app/client/schema/ (catalog, report, backoffice).
// API values are lowercase without accents; French labels live in lib/format.ts.

export type JobStatus =
    | "broadcasting"
    | "open"
    | "assigned"
    | "in_progress"
    | "completed"
    | "cancelled"
    | "expired"
    // Reserved: present in the enum, never produced yet.
    | "draft"
    | "published"
    | "disputed";

export type PayUnit = "forfait" | "heure" | "jour";

export type ReportReason = "no_show" | "unpaid" | "fake_job" | "inappropriate" | "unsafe" | "other";

export type ReportStatus = "open" | "resolved" | "dismissed";

export type Commune =
    | "abobo"
    | "adjame"
    | "anyama"
    | "attecoube"
    | "bingerville"
    | "cocody"
    | "koumassi"
    | "marcory"
    | "plateau"
    | "port_bouet"
    | "songon"
    | "treichville"
    | "yopougon";

export type Category = { id: number; name: string; slug: string };

export type Skill = { id: number; name: string };

/** One entry of the catalogue of small bara. */
export type JobType = { id: number; name: string; category_id: number };

/** What went wrong, on a goomboiste or on a goombosend (`rude` belongs to both families). */
export type ReviewIssue =
    | "late"
    | "no_show"
    | "poor_work"
    | "left_early"
    | "rude"
    | "unpaid"
    | "paid_less"
    | "job_differs"
    | "unsafe";

export type Review = {
    id: number;
    job_id: number;
    job_title: string;
    author: { id: number; full_name: string; photo_url: string | null };
    target_id: number;
    rating: number;
    issues: ReviewIssue[];
    comment: string | null;
    created_time: string;
};

// --- Back-office -------------------------------------------------------------

export type Stats = {
    users_total: number;
    users_suspended: number;
    reports_open: number;
    available_now: number;
    jobs_total: number;
    jobs_open: number;
    jobs_in_progress: number;
    jobs_completed: number;
    completion_rate_percent: number;
    reviews_total: number;
    rating_avg_global: number | null;
    jobs_assigned: number;
    jobs_cancelled: number;
    jobs_expired: number;
    candidates_total: number;
    fill_rate_percent: number;
    avg_first_candidate_minutes: number | null;
};

export type AdminJob = {
    id: number;
    title: string;
    category: Category;
    owner: { id: number; full_name: string };
    commune: Commune;
    quartier: string;
    pay_amount: number;
    pay_unit: PayUnit;
    workers_needed: number;
    accepted_count: number;
    candidates_count: number;
    scheduled_at: string;
    status: JobStatus;
    is_hidden: boolean;
    diffusion_circle: number;
    created_time: string;
};

export type AdminJobDetail = AdminJob & {
    description: string;
    photo_urls: string[];
    hidden_reason: string | null;
    cancel_reason: string | null;
    diffusion: {
        circle: number;
        radius_km: number;
        next_at: string | null;
        circles: { circle: number; notified: number }[];
    };
};

export type AdminReport = {
    id: number;
    reason: ReportReason;
    details: string;
    status: ReportStatus;
    reporter: { id: number; full_name: string };
    target_user: { id: number; full_name: string; is_active: boolean } | null;
    job: { id: number; title: string; status: JobStatus; is_hidden: boolean } | null;
    admin_note: string | null;
    resolved_at: string | null;
    created_time: string;
};

export type AdminUser = {
    id: number;
    full_name: string;
    phone: string | null;
    photo_url: string | null;
    commune: Commune | null;
    quartier: string | null;
    is_active: boolean;
    rating_avg: number | null;
    rating_count: number;
    jobs_done: number;
    suspended_reason: string | null;
    is_available: boolean;
    jobs_published: number;
    jobs_accepted: number;
    reports_against: number;
    member_since: string;
    last_login_time: string | null;
};

export type AdminUserDetail = AdminUser & {
    bio: string | null;
    skills: Skill[];
    recent_jobs: AdminJob[];
    recent_accepted: AdminJob[];
    reports: AdminReport[];
    reviews: Review[];
};

export type AdminCategory = {
    id: number;
    name: string;
    slug: string;
    is_active: boolean;
    sort_order: number;
    jobs_count: number;
};

export type AdminSkill = {
    id: number;
    name: string;
    is_active: boolean;
    sort_order: number;
    users_count: number;
};

export type AdminJobType = {
    id: number;
    name: string;
    category: Category;
    is_active: boolean;
    sort_order: number;
    jobs_count: number;
};

export type JobTypeInput = { name?: string; category_id?: number; sort_order?: number; is_active?: boolean };

export type DiffusionSetting = {
    first_circle_size: number;
    initial_radius_km: number;
    circle_delay_seconds: number;
    radius_steps_km: number[];
};

export type MemberRole = "goomboiste" | "goombosend";

export type ReferentialInput = { name?: string; sort_order?: number; is_active?: boolean };
