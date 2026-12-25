Dad’s voice

The five laps and the arrival home use a fictional voice generated with Sound. The Spanish subtitles are in RADIO in scripts/journey.gd. The player in scripts/game.gd loads the following files in order:

one.ogg      ¿Me copias, mijo? Si ves algo raro, dame un cambio de luces.
two.ogg      Fíjate bien, mi vida. Ese carro de alante es el mío.
three.ogg    ¿Te acuerdas de la matiné? ¡No nos perdíamos un domingo tú y yo!
four.ogg     Tranquilo, mijo. Se fue la luz. Mira por el espejo.
five.ogg     Ya estamos llegando a casa. Esta vez… no me sueltes la mano.
arrival.ogg  Llegamos, mi niño. Ya puedes apagar el carro.

Use mono Ogg Vorbis at 32 kHz with looping disabled. Keep the voice dry because the game adds radio tuning and mixes the ambience in real time. When replacing a line, keep its filename, use a clip shorter than five seconds and keep peaks below −3 dB.

Godot imports the clips when the project opens. Export the game again to include updated recordings.
