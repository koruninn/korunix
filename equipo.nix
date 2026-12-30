{
  canal = "unstable";
  arquitectura = "x86_64-linux";

  # Menú de arranque gráfico para la Ally.
  refind = true;
  refindMando = true;

  # Steam queda seleccionado, pero podemos elegir Umbriel o GNOME.
  sesionPredeterminada = "steam";
  inicioAutomaticoSteam = false;

  habilitarUmbriel = true;

  gamescopeForzarComposicion = true;

  navegadorPredeterminado = "firefox";

  # Pantalla integrada de la Ally.
  pantalla = {
    nombre = "eDP-1";
    modo = "1920x1080@120";
    escala = 1.0;
    # Ubicar la pantalla integrada debajo del área externa (coordenadas lógicas).
    posicion = [0 1080];
  };
}
