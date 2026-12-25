La voz del padre

Las cinco vueltas y la llegada a casa usan una voz ficticia generada con Sound. Los subtítulos están en RADIO, en scripts/viaje.gd. El reproductor de scripts/juego.gd espera los siguientes nombres.

uno.ogg     ¿Me copias, mijo? Si ves algo raro, dame un cambio de luces.
dos.ogg     Fíjate bien, mi vida. Ese carro de alante es el mío.
tres.ogg    ¿Te acuerdas de la matiné? ¡No nos perdíamos un domingo tú y yo!
cuatro.ogg  Tranquilo, mijo. Se fue la luz. Mira por el espejo.
cinco.ogg   Ya estamos llegando a casa. Esta vez… no me sueltes la mano.
fin.ogg     Llegamos, mi niño. Ya puedes apagar el carro.

Las pistas son Ogg Vorbis mono a 32 kHz, sin bucle. La voz se conserva seca porque el juego añade la sintonía y mezcla el ambiente en tiempo real. Para sustituir una frase, conserva el nombre, deja menos de 5 segundos por intervención y mantén los picos por debajo de −3 dB.

Godot importa estos audios al abrir el proyecto. Las versiones exportadas se actualizan al exportar de nuevo.
