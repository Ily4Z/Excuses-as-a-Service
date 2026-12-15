# Partie B - Réponses

## Question 1

Les instructions qui changent rarement sont celles du début du Dockerfile : le FROM, le WORKDIR, la copie des package*.json et le npm ci. Elles changent seulement si on ajoute ou met à jour une dépendance. Ce qui change à chaque commit c'est le code, donc le COPY . . et le npm run build.

On copie les package*.json avant le reste à cause du cache de Docker. Docker garde chaque étape en cache et si une étape change, il refait toutes celles qui viennent après. Si on copiait tout le code d'un coup avant le npm ci, il faudrait réinstaller toutes les dépendances à chaque petite modif du code. Là, tant que les dépendances ne changent pas, le npm ci reste en cache. Je l'ai vu pendant le TP, au deuxième build il y avait CACHED sur le npm ci et c'était beaucoup plus rapide.

## Question 2

Sans le .dockerignore, Docker copierait tout le dossier dans l'image avec le COPY . . Ça veut dire le dossier .git avec tout l'historique, le node_modules et le dist s'ils existent en local, et surtout le .env qui peut contenir des mots de passe. Le build serait plus lent, l'image plus lourde, et on risquerait de mettre des secrets dans l'image. En plus le cache marcherait moins bien parce que le moindre changement dans .git referait le COPY.

## Question 3

L'image c'est le modèle, elle ne change pas. Le conteneur c'est ce qu'on lance à partir de l'image, on peut en lancer plusieurs depuis la même image.

Quand un conteneur est arrêté il n'est pas supprimé. On le voit encore avec docker ps -a, on peut lire ses logs et le redémarrer avec docker start. Les fichiers qu'il a écrits sont gardés jusqu'à ce qu'on fasse docker rm. Après un docker rm tout est perdu, c'est pour ça qu'on utilise des volumes pour les bases de données.

## Question 4

npm install peut installer des versions plus récentes que prévu parce que dans le package.json les versions ont un ^ (par exemple ^8.23.1 accepte aussi 8.24). Il peut aussi modifier le package-lock.json.

npm ci installe exactement les versions écrites dans le package-lock.json et ne le modifie jamais. Si le lock et le package.json ne correspondent pas, il s'arrête avec une erreur. C'est fait pour les builds automatiques comme dans un Dockerfile.

Le lock file garantit que tout le monde installe exactement les mêmes versions, sur mon Mac comme sur le serveur. Ça évite le classique "ça marche chez moi mais pas en prod".

## Question 5

Une image de 400 Mo met plus de temps à être envoyée sur le registre et à être téléchargée par le serveur, donc les déploiements sont plus lents. Ça prend aussi plus de place et plus de bande passante. Et il y a un problème de sécurité : plus il y a de paquets dans l'image, plus il y a de risques de failles, alors que les outils de dev comme TypeScript ou Jest ne servent à rien en prod.

Pendant le TP mon image faisait 634 Mo avant le multi-stage et 407 Mo après, en enlevant les devDependencies avec npm ci --omit=dev.

## Question 6

Dans un conteneur, localhost c'est le conteneur lui-même. Donc quand l'appli cherche la base sur localhost:5432, elle la cherche dans son propre conteneur où il n'y a pas de Postgres, et ça donne une erreur ECONNREFUSED.

En local ça marche parce que le port 5432 de Postgres est publié sur le Mac avec -p 5432:5432.

Il faut mettre les deux conteneurs sur le même réseau Docker (excuses-net) et utiliser le nom du conteneur à la place de localhost. Docker sait que db correspond au conteneur Postgres, donc on met db:5432 dans le DATABASE_URL. Sur Render c'est l'adresse donnée par Neon qu'on utilise.

# TP2 - Pipeline CI/CD

## Question 1 : checkout et setup-node

Le runner GitHub démarre avec une machine vide, il n'a pas mon code. actions/checkout clone le dépôt sur le runner, au commit qui a déclenché le workflow. Il passe avant npm ci parce qu'il faut que package.json et package-lock.json soient sur le disque pour installer les dépendances.

actions/setup-node installe la version de Node demandée (la 24 dans mon workflow) et l'ajoute au PATH. Avec cache: npm il garde aussi le cache des paquets entre les runs. Sans lui, on utiliserait la version de Node qui est déjà installée sur le runner, qui n'est pas forcément la 24. Les tests pourraient alors tourner avec une autre version que celle de la production, et on n'aurait pas le cache.

## Question 2 : sha-... contre latest

Le tag latest se déplace à chaque nouveau push, donc on ne sait pas quelle version il contient à un moment donné. Le tag sha-xxxxxxx correspond à un commit précis et ne bouge plus. En production on sait donc exactement quel code tourne, et /version affiche le même commit.

Pour le retour arrière, il suffit de redéployer un ancien tag sha. Je l'ai testé : j'ai relancé le deploy hook avec l'ancien tag du TP1 et /version a affiché l'ancien commit. Avec latest, l'ancienne image serait écrasée et on ne saurait plus laquelle remettre.

## Question 3 : GITHUB_TOKEN contre PAT

Le GITHUB_TOKEN est créé automatiquement pour chaque run et il expire à la fin du job. Il ne marche que pour le dépôt du workflow et avec les permissions qu'on donne dans le fichier (ici packages: write). Il n'y a rien à stocker ni à renouveler.

Un PAT est lié à mon compte, il dure longtemps (jusqu'à son expiration) et peut agir sur tout ce que ses scopes autorisent. S'il fuit, c'est beaucoup plus grave. Le GITHUB_TOKEN est donc plus sûr pour docker login. Sa limite, c'est qu'il est restreint au dépôt : j'ai eu une erreur permission_denied: write_package au début, parce que le package avait été créé depuis mon Mac. J'ai dû donner l'accès en écriture au dépôt dans les réglages du package.

## Question 4 : secrets et variables

L'URL du deploy hook contient une clé : quiconque la connaît peut déclencher un déploiement sur mon service sans compte. C'est donc un secret. GitHub le masque dans les logs et on ne peut plus le relire après l'avoir enregistré.

APP_URL est juste l'adresse publique de mon appli, ce n'est pas sensible. Une variable est plus pratique, parce qu'on peut la lire et la modifier facilement.

Si le hook fuit, quelqu'un pourrait lancer des déploiements ou des retours arrière sur mon service. Il faut le régénérer avec Regenerate dans les réglages Render (l'ancienne URL ne marche plus), puis mettre à jour le secret dans GitHub.

## Question 5 : CI contre CD

La CI, c'est le job test : à chaque changement on installe, on vérifie le code (lint, build, tests unitaires et e2e) pour voir vite si on a cassé quelque chose. La CD, c'est le job deploy (avec image avant) : on livre le résultat sur le serveur.

En livraison continue, chaque changement qui passe les tests est prêt à partir en production, mais quelqu'un doit valider le déploiement à la main. En déploiement continu, il part en production tout seul. Mon pipeline fait du déploiement continu : dès que je fusionne sur main, l'image est construite, Render est mis à jour et Discord me prévient, sans action manuelle. Le seul contrôle est avant, avec la PR et le check test obligatoire.

## Question 6 : if: failure() au niveau du job

notify-ko est un job séparé qui dépend de test, image et deploy. Avec if: failure() au niveau du job, il se lance si un de ces jobs a échoué. Dans un step, failure() ne voit que les échecs des steps du même job. Un step de notification placé dans test ne saurait rien d'un échec de image ou de deploy. Et si un step échoue, les steps suivants sont sautés par défaut, donc la notification risquerait de ne pas partir correctement.

Sur une PR, image et deploy sont sautés. Un job sauté n'est pas un échec, donc notify-ko ne se lance que si test échoue, et pas à chaque PR.
