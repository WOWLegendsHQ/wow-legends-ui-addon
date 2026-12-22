Translate this addon
====================

1. Copy enUS.lua and name the copy after your language:

     deDE German      esES Spanish (Spain)           esMX Spanish (Latin America)
     frFR French      ruRU Russian                   koKR Korean
     itIT Italian     zhCN Chinese (simplified)      zhTW Chinese (traditional)
     ptBR Portuguese (Brazil)

2. In your copy, change the line near the top to your code and language name:

     WLUI.AddLocale("frFR", "Français", {

3. Translate the text on the RIGHT side. Never change the left side.

     ["Not wanted"] = "Non recherché",

4. Save the file as UTF-8 and restart the game (a /reload is not enough for a new file).

The addon uses the language of your game client. To choose another one, use the
button at the top right of the Home section, or type /wlui lang frFR  (or: auto).

Good to know
- You do not have to translate everything. What is missing shows in English.
- Keep every %s, in the same order, and keep \n (a new line). Do not use | in your text.
- Do not translate commands ($lfg, .dkskip, /wlui).
- Keep the names of buttons short. Long ones are drawn in a smaller font.
- Korean and Chinese letters need a game client in that language. Russian does not:
  on another client the addon draws it with the chat font, which has the letters.
- The last group in the file is what the realm itself sends (camp props,
  dungeons, the bounty clerk's notes). Anything else from the realm stays English.
- An update of the addon can delete your file. Keep a copy, and send it to us:
  if we ship it, everybody gets it, with your name.
  https://github.com/WOWLegendsHQ/wow-legends-ui-addon/issues
  or our Discord, see https://wow-legends.eu
