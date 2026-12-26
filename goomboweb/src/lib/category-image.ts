// Illustrations shipped in public/categories/<slug>.jpg (960x720), one per seeded category.
const KNOWN = new Set([
    "agriculture-et-travaux-exterieurs",
    "automobile",
    "autres-petits-travaux",
    "commerce-et-vente",
    "distribution",
    "evenementiel",
    "livraison-et-courses",
    "manutention-et-demenagement",
    "nettoyage-et-entretien",
    "restauration",
]);

/** The picture of a category; a category created later falls back on the generic one. */
export const categoryImage = (slug: string | null | undefined) =>
    `/categories/${slug && KNOWN.has(slug) ? slug : "autres-petits-travaux"}.jpg`;
