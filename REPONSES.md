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
