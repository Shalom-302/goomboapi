import type { Metadata } from "next";
import Link from "next/link";
import { BRAND } from "@/lib/brand";

export const metadata: Metadata = {
    title: "Confidentialité",
    description: `Ce que ${BRAND.name} fait de votre position et de vos informations.`,
};

const SECTIONS: { title: string; paragraphs: string[] }[] = [
    {
        title: "Votre position",
        paragraphs: [
            "Votre position n'est collectée que lorsque vous appuyez sur « Je suis disponible », et seulement pour la durée de cette disponibilité : 2 heures, renouvelables par vous. Elle est prise à ce moment-là, pas en continu : il n'y a aucun suivi de vos déplacements, et rien n'est relevé quand l'application est fermée.",
            "Elle n'est jamais affichée avec précision. Les autres membres voient une distance arrondie (« à 800 m ») ou une zone d'environ un kilomètre, sans votre nom.",
            "Dès que votre disponibilité se termine, parce que vous l'arrêtez ou parce que les 2 heures sont écoulées, votre position est effacée de nos serveurs.",
        ],
    },
    {
        title: "Le lieu d'un bara",
        paragraphs: [
            "Quand vous publiez un bara, son adresse et son emplacement exacts ne sont montrés qu'à vous et aux goomboistes qui l'ont accepté. Les autres voient la commune, le quartier et un point approximatif sur la carte.",
        ],
    },
    {
        title: "Votre numéro de téléphone",
        paragraphs: [
            "Votre compte se crée avec votre numéro WhatsApp et un nom ou un pseudo. Nous ne demandons ni e-mail, ni mot de passe, ni pièce d'identité.",
            "Votre numéro n'est jamais montré aux autres membres : vous vous écrivez dans l'application une fois le bara accepté, et vous échangez vos numéros seulement si vous le voulez. Notre équipe de modération peut le voir pour traiter un signalement.",
        ],
    },
    {
        title: "Ce que les autres voient de vous",
        paragraphs: [
            "Votre nom ou pseudo, votre photo si vous en mettez une, votre commune et votre quartier, vos compétences, votre présentation, votre note, vos avis et le nombre de bara réalisés.",
        ],
    },
    {
        title: "L'argent",
        paragraphs: [
            `${BRAND.name} est gratuit et ne traite aucun paiement : le montant d'un bara est une information, l'argent passe de la main à la main. Nous ne détenons donc aucune donnée bancaire ni de mobile money.`,
        ],
    },
    {
        title: "Signalements et modération",
        paragraphs: [
            "Vous pouvez signaler un bara ou une personne avec qui vous avez partagé un bara. Notre équipe lit chaque signalement et peut masquer un bara ou suspendre un compte. Elle ne lit pas vos conversations.",
        ],
    },
];

export default function PrivacyPage() {
    return (
        <article className="mx-auto max-w-3xl px-4 py-12 md:py-16">
            <h1 className="text-3xl font-bold tracking-tight md:text-4xl">Confidentialité</h1>
            <p className="mt-4 text-lg text-muted">
                En bref : votre position ne sert que pendant que vous êtes disponible, elle n&apos;est jamais montrée précisément, et elle est effacée
                ensuite.
            </p>

            <div className="mt-10 space-y-8">
                {SECTIONS.map((s) => (
                    <section key={s.title}>
                        <h2 className="text-xl font-semibold">{s.title}</h2>
                        <div className="mt-3 space-y-3 leading-relaxed text-ink/85">
                            {s.paragraphs.map((p) => (
                                <p key={p}>{p}</p>
                            ))}
                        </div>
                    </section>
                ))}
            </div>

            <p className="mt-12 text-sm text-muted">
                <Link href="/" className="font-semibold text-brand underline-offset-2 hover:underline">
                    Retour à l&apos;accueil
                </Link>
            </p>
        </article>
    );
}
