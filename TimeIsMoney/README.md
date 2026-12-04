# Time Is Money – cadran Garmin Forerunner 165

- Le fond (`resources/drawables/dial.png`) est généré par `python3 tools/make_dial.py`
  (Pillow requis). Le script produit aussi `preview.png` et l'icône.
- Les aiguilles et la trotteuse sont dessinées dans `source/TimeIsMoneyView.mc`.

Compiler : SDK Connect IQ (VS Code > "Monkey C: Build for Device" > fr165),
tester dans le simulateur, puis "Export Project" (.iq) et envoi sur le Connect IQ Store.
