# Piano apprentissage

Appli Mac pour apprendre le piano avec le Komplete Kontrol S49 MK2 : les touches à jouer s'allument sur le clavier.

## Installer l'appli (sans Terminal ensuite)

Une seule fois, puis après chaque mise à jour, dans Terminal depuis le dossier du projet :

```
./scripts/creer-appli.sh
```

L'appli « Piano Apprentissage » est alors dans ton dossier Applications (le tien, `~/Applications`) : ouvre-la depuis le Launchpad, Spotlight ou le Finder, et garde-la dans le Dock.

## Lancer l'appli depuis Terminal (pour le développement)

Branche le clavier sur le hub USB alimenté, puis dans Terminal, depuis le dossier du projet :

```
swift run PianoApp
```

Ouvre ensuite un fichier MIDI (un exemple est fourni : `Exemples/au-clair-de-la-lune.mid`, avec piano main droite, piano main gauche, basse et batterie).

- **Lecture** : barre d'espace, ou les boutons. Reculer ou avancer de 5 secondes.
- **Tempo** : de 25 % à 150 %, sans changer la hauteur des notes.
- **Boucle** : « Début boucle » et « Fin boucle » pendant la lecture, puis la case « Boucle ».
- **Pistes** (à droite) : coupe le son d'une piste pour la jouer toi-même par-dessus le reste, et choisis quelles pistes s'allument (main droite en vert, main gauche en bleu).
- **Notes à l'écran** : elles descendent vers le clavier ; joue-les quand elles touchent le bas. Les touches que tu enfonces s'affichent en jaune.
- **Lumières du clavier** : les notes à jouer s'allument fort, celles qui arrivent juste après s'allument plus faiblement.

Si le clavier reste éteint après avoir quitté l'appli, débranche-le et rebranche-le sur le hub.

## Étape 1 : test des lumières

Ce petit programme vérifie qu'on peut piloter les lumières au-dessus des touches.

1. Branche le S49 MK2 en USB et **quitte Komplete Kontrol** (et tout logiciel Native Instruments).
2. Sur la page GitHub du projet, clique sur **Code > Download ZIP**, puis décompresse le dossier.
3. Ouvre **Terminal**, tape `cd ` (avec un espace), glisse le dossier décompressé dans la fenêtre, puis Entrée.
4. Tape `swift run TestLumieres` puis Entrée. La première fois, la compilation prend environ une minute.

Le programme fait 4 tests :

1. une lumière verte parcourt le clavier de gauche à droite ;
2. l'accord de Do majeur s'allume en bleu autour du Do central ;
3. et 4. chaque touche prend une couleur différente (palette), 8 secondes chacun.

Si macOS demande une autorisation (Surveillance de l'entrée), accepte-la pour Terminal, puis relance `swift run TestLumieres`.

Le protocole USB vient du projet open source [SynthesiaKontrol](https://github.com/ojacques/SynthesiaKontrol) (licence MIT).
