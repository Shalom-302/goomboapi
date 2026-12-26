import { Download, HandCoins, type LucideIcon, MapPin, MessageCircle, Megaphone, ShieldCheck, Star, Zap } from "lucide-react";
import Link from "next/link";
import { HomeCatalog } from "@/components/home/catalog";
import { Button } from "@/components/ui/button";
import { BRAND } from "@/lib/brand";

const PILLARS: { icon: LucideIcon; title: string; text: string }[] = [
    {
        icon: Megaphone,
        title: "Publier",
        text: "Décharger un camion, nettoyer une cour, distribuer des flyers : choisissez votre bara dans la liste ou écrivez-le, indiquez le montant et le lieu. Moins d'une minute.",
    },
    {
        icon: MapPin,
        title: "Localiser",
        text: "Les goomboistes disponibles les plus proches sont prévenus en premier, puis le cercle s'élargit. Celui qui est à côté arrive vite.",
    },
    {
        icon: MessageCircle,
        title: "Connecter",
        text: "Le premier qui accepte est pris, comme pour une course. Vous vous écrivez tout de suite dans l'application pour vous retrouver.",
    },
];

const STEPS: { who: string; lines: string[] }[] = [
    {
        who: "Vous avez un bara à donner",
        lines: ["Publiez votre bara : quoi, où, quand, combien.", "Un goomboiste proche l'accepte.", "Le travail fait, vous le payez de la main à la main et vous donnez votre avis."],
    },
    {
        who: "Vous cherchez un bara",
        lines: ["Appuyez sur « Je suis disponible ».", "Un bara tombe près de vous : acceptez-le avant les autres.", "Faites le travail, recevez votre argent, gagnez votre réputation."],
    },
];

export default function HomePage() {
    return (
        <>
            <section className="mx-auto max-w-6xl px-4 pt-12 pb-14 md:pt-20 md:pb-20">
                <p className="inline-flex items-center gap-2 rounded-full bg-soft px-3 py-1.5 text-sm font-semibold text-brand-dark">
                    <Zap className="size-4" /> Abidjan · 100 % gratuit
                </p>
                <h1 className="mt-5 max-w-3xl text-4xl font-bold tracking-tight text-balance md:text-6xl">{BRAND.tagline}</h1>
                <p className="mt-5 max-w-2xl text-lg text-muted">
                    {BRAND.name} met en relation ceux qui ont un petit travail à donner et ceux qui sont disponibles, là, tout près. Un bara publié, un
                    goomboiste qui accepte, et c&apos;est parti.
                </p>
                <p className="mt-4 text-sm text-muted">Inscription avec votre numéro WhatsApp et un nom ou un pseudo. Rien d&apos;autre.</p>

                <div id="telecharger" className="mt-8 max-w-2xl scroll-mt-20 rounded-3xl bg-surface p-5 shadow-soft md:p-6">
                    <h2 className="text-lg font-semibold">Installer {BRAND.name} sur votre téléphone</h2>
                    <Button asChild size="lg" className="mt-4 h-auto min-h-13 w-full py-3 whitespace-normal sm:w-auto">
                        <a href={BRAND.downloadUrl} download rel="noopener">
                            <Download /> Télécharger l&apos;application Android (APK)
                        </a>
                    </Button>
                    <ol className="mt-4 space-y-2 text-sm text-muted">
                        <li>
                            1. Ouvrez le fichier téléchargé. Si Android le demande, autorisez l&apos;installation depuis votre navigateur (« Autoriser
                            cette source »), puis appuyez sur Installer.
                        </li>
                        <li>2. C&apos;est une version de test, pas encore sur le Play Store : pour la mettre à jour, téléchargez-la de nouveau ici.</li>
                    </ol>
                </div>
                <Link href="#comment" className="mt-5 inline-block text-sm font-semibold text-brand underline-offset-2 hover:underline">
                    Comment ça marche
                </Link>
            </section>

            <section id="comment" className="scroll-mt-20 border-y bg-surface">
                <div className="mx-auto max-w-6xl px-4 py-14 md:py-20">
                    <h2 className="text-2xl font-bold md:text-3xl">Trois gestes, pas plus</h2>
                    <ul className="mt-8 grid gap-4 md:grid-cols-3">
                        {PILLARS.map((p) => (
                            <li key={p.title} className="rounded-3xl bg-paper p-6">
                                <span className="flex size-11 items-center justify-center rounded-2xl bg-brand text-on-brand">
                                    <p.icon className="size-5" />
                                </span>
                                <h3 className="mt-4 text-lg font-semibold">{p.title}</h3>
                                <p className="mt-2 text-sm leading-relaxed text-muted">{p.text}</p>
                            </li>
                        ))}
                    </ul>

                    <div className="mt-10 grid gap-4 md:grid-cols-2">
                        {STEPS.map((s) => (
                            <div key={s.who} className="rounded-3xl border border-line p-6">
                                <h3 className="font-semibold">{s.who}</h3>
                                <ol className="mt-4 space-y-3">
                                    {s.lines.map((line, i) => (
                                        <li key={line} className="flex gap-3 text-sm">
                                            <span className="flex size-6 shrink-0 items-center justify-center rounded-full bg-soft text-xs font-bold text-brand-dark">{i + 1}</span>
                                            <span>{line}</span>
                                        </li>
                                    ))}
                                </ol>
                            </div>
                        ))}
                    </div>
                </div>
            </section>

            <section id="bara" className="mx-auto max-w-6xl scroll-mt-20 px-4 py-14 md:py-20">
                <h2 className="text-2xl font-bold md:text-3xl">Quels bara ?</h2>
                <p className="mt-2 max-w-2xl text-muted">Des petits travaux physiques, ponctuels et payés. Quelques heures, une journée, et c&apos;est réglé.</p>
                <div className="mt-8">
                    <HomeCatalog />
                </div>
            </section>

            <section className="border-t bg-surface">
                <div className="mx-auto grid max-w-6xl gap-4 px-4 py-14 md:grid-cols-3 md:py-20">
                    <div className="rounded-3xl bg-brand p-6 text-on-brand">
                        <HandCoins className="size-6" />
                        <h2 className="mt-4 text-xl font-bold">100 % gratuit</h2>
                        <p className="mt-2 text-sm leading-relaxed opacity-90">
                            Ni abonnement, ni commission, ni paiement dans l&apos;application. Le montant du bara est convenu d&apos;avance et l&apos;argent passe
                            de la main à la main.
                        </p>
                    </div>
                    <div className="rounded-3xl bg-paper p-6">
                        <Star className="size-6 text-brand" />
                        <h2 className="mt-4 text-xl font-bold">La confiance se gagne</h2>
                        <p className="mt-2 text-sm leading-relaxed text-muted">
                            À la fin de chaque bara, chacun note l&apos;autre et dit ce qui n&apos;a pas marché. La note et le nombre de bara réalisés
                            s&apos;affichent sur le profil.
                        </p>
                    </div>
                    <div className="rounded-3xl bg-paper p-6">
                        <ShieldCheck className="size-6 text-brand" />
                        <h2 className="mt-4 text-xl font-bold">Votre position reste à vous</h2>
                        <p className="mt-2 text-sm leading-relaxed text-muted">
                            Elle n&apos;est utilisée que pendant votre disponibilité, jamais montrée avec précision, puis effacée.
                        </p>
                        <Link href="/confidentialite" className="mt-3 inline-block text-sm font-semibold text-brand underline-offset-2 hover:underline">
                            Lire nos engagements
                        </Link>
                    </div>
                </div>
            </section>
        </>
    );
}
