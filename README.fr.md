<img alt="HealthMore" src="docs/branding/icon-readme.png" width="96" height="96">

# HealthMore - Suivi de santé

[简体中文](README.md) · [繁體中文](README.zh-Hant.md) · [English](README.en.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · [Italiano](README.it.md)

<!-- distribution-links:start -->
**Téléchargement gratuit**

<a href="https://apps.apple.com/app/id6853467463"><img src="assets/badges/app-store-fr.svg" alt="Télécharger dans l’App Store" width="127" height="40"></a> <a href="https://play.google.com/store/apps/details?id=com.ct106.healthmore"><img src="assets/badges/google-play-fr.png" alt="Disponible sur Google Play" width="135" height="40"></a> <a href="https://healthmore.ct106.com/download/healthmore.apk?v=9"><img src="assets/badges/android-apk.svg" alt="Télécharger l’APK Android" width="135" height="40"></a>

App Store en cours d’examen · Google Play pas encore disponible
<!-- distribution-links:end -->

**La version 1.0 est en cours de préparation ; sa disponibilité en boutique dépend de l’examen. L’app fonctionne hors ligne, ne collecte pas de statistiques d’utilisation et ne transfère aucun relevé de santé.**

HealthMore ne collecte aucune statistique d’utilisation et n’envoie aucun relevé de santé ni identifiant d’appareil à un serveur. Les versions iOS et Google Play ne font aucune requête réseau. Ce n’est que lorsque vous touchez explicitement Rechercher les mises à jour dans l’APK Android direct que l’app envoie une requête HTTPS GET à https://healthmore.ct106.com/download/update_android.json pour récupérer uniquement les informations de version. Les journaux de connexion ordinaires du serveur peuvent contenir votre adresse IP et votre User-Agent. Aucun accès réseau en arrière-plan. Choisir de télécharger une nouvelle version ouvre le navigateur système.

Mettez à jour les versions iOS et Google Play depuis leurs boutiques respectives. Dans la version APK Android directe, vous pouvez rechercher manuellement les mises à jour dans les réglages ; le choix d’un téléchargement ouvre le navigateur système. La vérification récupère uniquement des informations de version. Les clés de signature APK peuvent différer selon le canal de distribution : continuez donc les mises à jour via votre canal d’origine. Ne désinstallez pas l’app simplement pour changer de canal, car cela peut supprimer vos relevés locaux. Créez d’abord une sauvegarde chiffrée.

L’APK 1.0 (build 9) disponible directement sur le site comprend 100 indicateurs complémentaires. Pour les indicateurs système pris en charge, choisissez explicitement d’enregistrer un nouveau relevé dans Apple Santé ou Health Connect, puis autorisez l’écriture de ce type dans la fenêtre d’autorisation du système. Le fournisseur stocke le nouveau relevé sans copie dans la base de données de l’app. Modifiez ou supprimez les relevés système existants dans l’app de santé d’origine. Les types de relevés structurés pris en charge nécessitent une autorisation de lecture distincte et sont consultés sur l’appareil. Il n’y a ni écriture automatique ni transmission réseau.

Complétez les données que votre app de santé ne permet pas de noter. Saisissez manuellement l’acide urique, la créatinine, les marqueurs hépatiques et les lipides sanguins issus de vos analyses. Connectez Apple Santé ou Health Connect si vous le souhaitez pour retrouver les mesures existantes prises en charge, vos relevés et les tendances à long terme.

## Conçu pour les analyses et bilans de santé

- **100 indicateurs complémentaires d’analyses** — Parcourez 14 catégories, dont la numération sanguine, les fonctions hépatique et rénale, les lipides et l’inflammation. Recherchez les noms ou abréviations, créez des indicateurs personnalisés et activez la santé système pour afficher les indicateurs pris en charge par votre plateforme.
- **Connectez votre app de santé** — Les données de santé système sont désactivées par défaut. Connectez Apple Santé sur iOS ou iPadOS, ou Health Connect sur Android, si vous le souhaitez ; autorisez l’accès aux indicateurs pris en charge et consultez vos mesures existantes avec vos relevés manuels.
- **Historique et tendances** — Consultez les graphiques par jour, semaine, mois, semestre et année. Consultez et modifiez les relevés d’origine.
- **Vos données vous appartiennent** — Aucun compte requis. Stockez les relevés localement, exportez une sauvegarde chiffrée et fusionnez-la manuellement sur un autre appareil. L’app fonctionne entièrement hors ligne et n’envoie pas de statistiques d’utilisation. Activez le verrouillage dans les réglages pour protéger l’accès à vos relevés.
- **Espace d’exportation dédié** — Créez des rapports de santé PDF, des documents d’analyse Markdown, des fichiers CSV, XLSX, JSON ou des cartes PNG par date, indicateur et source, entièrement sur votre appareil.
- **Rappels de saisie et notifications** — Définissez plusieurs rappels locaux par indicateur, ponctuels ou répétitifs avec des horaires personnalisés quotidiens, hebdomadaires ou mensuels. Touchez une notification pour ouvrir la saisie de l’indicateur. Mettez en pause, activez, modifiez ou supprimez les rappels ; aucune connexion Internet n’est nécessaire.

Pour les relevés personnels uniquement. Ni diagnostic médical ni conseil de traitement.

## Rappels de saisie et notifications

Ajoutez un rappel depuis le détail d’un indicateur, choisissez une date et une heure puis une occurrence unique, chaque jour ou tous les N jours, chaque semaine ou toutes les N semaines (choisissez les jours), ou chaque mois ou tous les N mois (choisissez le jour du mois). Les rappels répétitifs peuvent avoir une date de fin facultative. Activez, interrompez, modifiez ou supprimez chaque rappel ; toucher sa notification ouvre la saisie de l’indicateur. Les rappels sont planifiés sur l’appareil sans envoyer de données de santé. iOS ne peut anticiper qu’un nombre limité de notifications pour les horaires non pris en charge nativement : ouvrez régulièrement l’app pour les renouveler. Sur Android, la réception et l’exactitude horaire dépendent des autorisations de notification, d’alarme exacte et des restrictions système.

## Développement et compilation

- Le projet iOS se trouve dans ios/HealthMore.xcodeproj ; Android dans android/. Le catalogue partagé est dans shared/metrics/.
- Ouvrez le projet iOS avec Xcode et choisissez la cible HealthMore ; sur Android, utilisez Gradle.

```sh
cd android
./gradlew assembleDebug
```

## Tests et conventions de données

Les relevés conservent la valeur et l’unité d’origine ; la valeur normalisée est le produit de la valeur d’origine et du facteur de conversion. L’importation fusionne les données sans écraser les relevés existants ; aucune synchronisation automatique.

```sh
swift scripts/generate.swift
python3 scripts/test_catalog.py
python3 scripts/test_localizations.py
python3 scripts/build_healthmore_site.py
python3 scripts/test_website.py
```

- [Sauvegarde chiffrée et format d’échange (documentation en chinois)](docs/transfer.md)
- [Exigences et vérification de l’interface (documentation en chinois)](docs/ui-review.md) · [docs/requirements.md](docs/requirements.md)
- [Website](fr/index.html) · [Guide](fr/guide/index.html) · [Confidentialité](fr/privacy/index.html) · [Assistance](fr/support/index.html)

## Widgets et raccourcis

Chaque widget affiche un indicateur. Sur iOS, touchez et maintenez le widget, puis choisissez Modifier le widget. Sur Android, choisissez l’indicateur lors de l’ajout du widget. Ajoutez un widget pour chaque autre indicateur. Touchez une valeur pour le détail ou + pour saisir un relevé. Sur Android, appuyez longuement sur l’icône de l’app. Sur iOS, recherchez HealthMore dans Raccourcis pour enregistrer ou interroger les relevés locaux. Sur iOS, Saisie rapide prend un indicateur et une valeur, puis enregistre un relevé à l’heure actuelle sans ouvrir l’app. L’unité préférée est utilisée par défaut. Choisissez Enregistrer la mesure pour préciser l’heure.

Après ajout d’un widget, d’autres personnes peuvent voir le nom de l’indicateur sélectionné, les relevés locaux et les heures. Les widgets peuvent afficher un aperçu local limité de données de santé système autorisées, sans copie dans la base de données des relevés locaux. Le verrouillage de l’app désactive l’affichage et bloque les lectures et écritures par les raccourcis. Vérifiez l’utilisation des résultats par les actions suivantes de Raccourcis.
