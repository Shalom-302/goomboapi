"use client";

import { useQuery } from "@tanstack/react-query";
import { categoryImage } from "@/lib/category-image";
import { catalogApi } from "@/services/catalog";

const EXAMPLES_PER_CATEGORY = 4;

/** The categories of bara, each with a few entries of the catalogue as examples. */
export function HomeCatalog() {
    const categories = useQuery({ queryKey: ["categories"], queryFn: catalogApi.categories });
    // The examples are a bonus: the section stands without them.
    const jobTypes = useQuery({ queryKey: ["job-types"], queryFn: catalogApi.jobTypes });

    if (categories.isLoading) {
        return (
            <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3" aria-busy="true">
                {[0, 1, 2, 3, 4, 5].map((i) => (
                    <div key={i} className="h-56 animate-pulse rounded-3xl bg-soft" />
                ))}
            </div>
        );
    }
    if (categories.error) {
        return (
            <p className="rounded-3xl border border-dashed border-line px-6 py-8 text-center text-sm text-muted">
                La liste des bara n&apos;a pas pu être chargée.{" "}
                <button type="button" onClick={() => categories.refetch()} className="cursor-pointer font-semibold text-brand underline-offset-2 hover:underline">
                    Réessayer
                </button>
            </p>
        );
    }
    if (!categories.data?.length) {
        return <p className="rounded-3xl border border-dashed border-line px-6 py-8 text-center text-sm text-muted">Les catégories de bara arrivent bientôt.</p>;
    }

    return (
        <ul className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
            {categories.data.map((c) => {
                const examples = (jobTypes.data ?? []).filter((t) => t.category_id === c.id).slice(0, EXAMPLES_PER_CATEGORY);
                return (
                    <li key={c.id} className="overflow-hidden rounded-3xl bg-surface shadow-soft">
                        <img src={categoryImage(c.slug)} alt="" width={960} height={720} loading="lazy" className="aspect-[16/9] w-full bg-soft object-cover" />
                        <div className="p-5">
                            <p className="font-display font-semibold">{c.name}</p>
                            {examples.length > 0 && <p className="mt-1.5 text-sm text-muted">{examples.map((t) => t.name).join(" · ")}</p>}
                        </div>
                    </li>
                );
            })}
        </ul>
    );
}
