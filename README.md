# Piano apprentissage

Appli Mac pour apprendre le piano avec le Komplete Kontrol S49 MK2 : les touches à jouer s'allument sur le clavier.

## Étape 1 : test des lumières

Ce petit programme vérifie qu'on peut piloter les lumières au-dessus des touches.

1. Branche le S49 MK2 en USB et **quitte Komplete Kontrol** (et tout logiciel Native Instruments).
2. Sur la page GitHub du projet, clique sur **Code > Download ZIP**, puis décompresse le dossier.
3. Ouvre **Terminal**, tape `cd ` (avec un espace), glisse le dossier décompressé dans la fenêtre, puis Entrée.
4. Tape `swift run` puis Entrée. La première fois, la compilation prend environ une minute.

Le programme fait 4 tests :

1. une lumière verte parcourt le clavier de gauche à droite ;
2. l'accord de Do majeur s'allume en bleu autour du Do central ;
3. et 4. chaque touche prend une couleur différente (palette), 8 secondes chacun.

Si macOS demande une autorisation (Surveillance de l'entrée), accepte-la pour Terminal, puis relance `swift run`.

Le protocole USB vient du projet open source [SynthesiaKontrol](https://github.com/ojacques/SynthesiaKontrol) (licence MIT).
