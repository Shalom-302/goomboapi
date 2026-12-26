import { api, clean, unwrap } from "@/lib/api/client";
import type { Page } from "@/types/api";
import type {
    AdminCategory,
    AdminJob,
    AdminJobDetail,
    AdminJobType,
    AdminReport,
    AdminSkill,
    AdminUser,
    AdminUserDetail,
    DiffusionSetting,
    JobStatus,
    JobTypeInput,
    MemberRole,
    ReferentialInput,
    ReportReason,
    ReportStatus,
    Stats,
} from "@/types/goombo";

export const backofficeApi = {
    stats: () => unwrap<Stats>(api.get("/backoffice/stats")),

    users: (params: { q?: string; suspended?: boolean; role?: MemberRole; page?: number; size?: number }) =>
        unwrap<Page<AdminUser>>(api.get("/backoffice/users", { params: clean(params) })),
    user: (id: number) => unwrap<AdminUserDetail>(api.get(`/backoffice/users/${id}`)),
    suspendUser: (id: number, reason: string) =>
        unwrap<AdminUserDetail>(api.post(`/backoffice/users/${id}/suspend`, { reason })),
    reactivateUser: (id: number) => unwrap<AdminUserDetail>(api.post(`/backoffice/users/${id}/reactivate`)),

    reports: (params: { status?: ReportStatus; reason?: ReportReason; page?: number; size?: number }) =>
        unwrap<Page<AdminReport>>(api.get("/backoffice/reports", { params: clean(params) })),
    report: (id: number) => unwrap<AdminReport>(api.get(`/backoffice/reports/${id}`)),
    resolveReport: (id: number, input: { status: "resolved" | "dismissed"; admin_note: string }) =>
        unwrap<AdminReport>(api.post(`/backoffice/reports/${id}/resolve`, input)),

    categories: () => unwrap<AdminCategory[]>(api.get("/backoffice/categories")),
    createCategory: (input: { name: string; sort_order?: number }) =>
        unwrap<AdminCategory>(api.post("/backoffice/categories", input)),
    updateCategory: (id: number, input: ReferentialInput) =>
        unwrap<AdminCategory>(api.patch(`/backoffice/categories/${id}`, input)),

    jobTypes: (params: { category_id?: number; q?: string; page?: number; size?: number }) =>
        unwrap<Page<AdminJobType>>(api.get("/backoffice/job-types", { params: clean(params) })),
    createJobType: (input: { category_id: number; name: string; sort_order?: number }) =>
        unwrap<AdminJobType>(api.post("/backoffice/job-types", input)),
    updateJobType: (id: number, input: JobTypeInput) => unwrap<AdminJobType>(api.patch(`/backoffice/job-types/${id}`, input)),

    skills: () => unwrap<AdminSkill[]>(api.get("/backoffice/skills")),
    createSkill: (input: { name: string; sort_order?: number }) => unwrap<AdminSkill>(api.post("/backoffice/skills", input)),
    updateSkill: (id: number, input: ReferentialInput) => unwrap<AdminSkill>(api.patch(`/backoffice/skills/${id}`, input)),

    jobs: (params: { status?: JobStatus; hidden?: boolean; q?: string; page?: number; size?: number }) =>
        unwrap<Page<AdminJob>>(api.get("/backoffice/jobs", { params: clean(params) })),
    job: (id: number) => unwrap<AdminJobDetail>(api.get(`/backoffice/jobs/${id}`)),
    hideJob: (id: number, reason: string) => unwrap<AdminJobDetail>(api.post(`/backoffice/jobs/${id}/hide`, { reason })),
    unhideJob: (id: number) => unwrap<AdminJobDetail>(api.post(`/backoffice/jobs/${id}/unhide`)),
    diffuseNext: (id: number) => unwrap<AdminJobDetail>(api.post(`/backoffice/jobs/${id}/diffuse-next`)),

    diffusionSettings: () => unwrap<DiffusionSetting>(api.get("/backoffice/diffusion-settings")),
    updateDiffusionSettings: (input: DiffusionSetting) =>
        unwrap<DiffusionSetting>(api.put("/backoffice/diffusion-settings", input)),
};
