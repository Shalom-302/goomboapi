"use client";

import { ReferentialPage } from "@/components/admin/referential";
import { backofficeApi } from "@/services/backoffice";

export default function AdminCategoriesPage() {
    return (
        <ReferentialPage
            queryKey="admin-categories"
            alsoInvalidate={["categories", "admin-job-types"]}
            title="Catégories"
            noun="catégorie"
            hint="L'ordre ici est celui de l'application. Une catégorie désactivée n'est plus proposée à la publication ; les bara existants la gardent. Rien ne se supprime."
            list={backofficeApi.categories}
            create={backofficeApi.createCategory}
            update={backofficeApi.updateCategory}
            detail={(c) => `${c.jobs_count} bara · ${c.slug}`}
        />
    );
}
