import { api, unwrap } from "@/lib/api/client";
import type { Category, JobType } from "@/types/goombo";

export const catalogApi = {
    categories: () => unwrap<Category[]>(api.get("/categories")),
    jobTypes: () => unwrap<JobType[]>(api.get("/job-types")),
};
