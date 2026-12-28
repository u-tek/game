# Concept: the eclipse Lobby (2026-12-28)

A picture, not a screen: nothing in the game uses these files. The owner asked for a full design overhaul
("it looks so AI generated, especially the fonts") and sent ten references; this is the first answer, waiting
for their word. What is in it: our own capitals drawn from two shapes, the halo and the horn (`horn.py`); her
picture lit by an eclipse that is her halo (`window.py`); two interlocking plates, a glass lens and black
wells as the only press-me shape (`lobby2.py`). No cream paper, no orange, no mono type, no filler numbers.

Run it here (outputs are ignored or go elsewhere; never commit pictures of heroines):

    npm i --no-save @fontsource-variable/mona-sans --prefix fonts && pip install shapely
    python3 window.py && python3 lobby2.py l2.html && node shot.js l2.html lobby.png 720 1560 2

The words under War, District, Spire, Rival and Bag are placeholders. Mona Sans is under the SIL Open Font License.
