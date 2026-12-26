"use client";

import { ReferentialPage } from "@/components/admin/referential";
import { backofficeApi } from "@/services/backoffice";

export default function AdminSkillsPage() {
    return (
        <ReferentialPage
            queryKey="admin-skills"
            title="Compétences"
            noun="compétence"
            hint="Les compétences que les goomboistes mettent sur leur profil et qu'un bara peut exiger. Une compétence désactivée n'est plus proposée."
            list={backofficeApi.skills}
            create={backofficeApi.createSkill}
            update={backofficeApi.updateSkill}
            detail={(s) => `${s.users_count} goomboiste${s.users_count > 1 ? "s" : ""}`}
        />
    );
}
