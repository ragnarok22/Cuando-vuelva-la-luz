Cabin dialogue

The driver (TÚ) has six recordings generated with Sound in voice/driver/.
The keys in scripts/dialogue.gd match the filenames. Both routes start with
driver/destination.ogg after the first radio message.

Nino (NIÑO) has 36 recordings in voice/child/ generated with Sound using
the voice of a 20-year-old from Havana. His opening reply uses way.ogg.
Eight lines in Dialogue.CHILD still use subtitles alone:
ice_cream, sunday, stopped_car_clue, marquee_missed, wave_clue, power,
older and mirror_return. Add each recording as voice/child/<key>.ogg.

Keep the recordings dry. The MirrorChild bus adds a pair of soft, spatially
separated echoes and a fading reverb to give Nino a ghostly presence.
The driver and the radio bypass these effects.

Journey.say queues replies until the previous recording ends. The recording
length also sets the timing of the child's mouth movements. Keep a short
lead-in and tail so the animation stays aligned with the speech.

Dad’s voice

The five laps and the arrival home use a fictional voice generated with Sound. The Spanish subtitles and filenames are in RADIO and VOICE_CLIPS in scripts/journey.gd.

one.ogg      ¿Me copias, mijo? Si ves algo raro, dame un cambio de luces.
two.ogg      Fíjate bien, mi vida. Ese carro de alante es el mío.
three.ogg    ¿Te acuerdas de la matiné? ¡No nos perdíamos un domingo tú y yo!
four.ogg     Tranquilo, mijo. Se fue la luz. Mira por el espejo.
five.ogg     Ya estamos llegando a casa. Esta vez… no me sueltes la mano.
arrival.ogg  Llegamos, mi niño. Ya puedes apagar el carro.

Use mono Ogg Vorbis at 32 kHz with looping disabled. Keep the voice dry because the game adds radio tuning and mixes the ambience in real time. When replacing a line, keep its filename, use a clip shorter than five seconds and keep peaks below −3 dB.

Godot imports the clips when the project opens. Export the game again to include updated recordings.
