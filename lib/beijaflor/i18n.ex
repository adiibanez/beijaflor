defmodule Beijaflor.I18n do
  @moduledoc """
  Los textos de la página, en treinta idiomas, leídos de `priv/i18n/textos.json`
  al compilar. Para añadir o corregir un texto se edita ese archivo.
  """
  @archivo Path.expand("../../priv/i18n/textos.json", __DIR__)
  @external_resource @archivo
  @textos @archivo |> File.read!() |> Jason.decode!()

  @idiomas [
    {"es", "Español"},
    {"en", "English"},
    {"de", "Deutsch"},
    {"fr", "Français"},
    {"it", "Italiano"},
    {"pt", "Português"},
    {"ru", "Русский"},
    {"uk", "Українська"},
    {"pl", "Polski"},
    {"mk", "Македонски"},
    {"ca", "Català"},
    {"ro", "Română"},
    {"ja", "日本語"},
    {"ko", "한국어"},
    {"zh", "中文"},
    {"ar", "العربية"},
    {"hi", "हिन्दी"},
    {"ta", "தமிழ்"},
    {"ur", "اردو"},
    {"fa", "فارسی"},
    {"prs", "دری"},
    {"ps", "پښتو"},
    {"ku", "Kurdî (Kurmancî)"},
    {"ckb", "کوردی (سۆرانی)"},
    {"dv", "ދިވެހި"},
    {"am", "አማርኛ"},
    {"ti", "ትግርኛ"},
    {"tw", "Twi (Asante)"},
    {"gsw", "Lozärndütsch"},
    {"wae", "Wallisertitsch (Lötschental)"}
  ]
  @codigos Enum.map(@idiomas, &elem(&1, 0))

  def idiomas, do: @idiomas
  def defecto, do: "es"
  def valido?(codigo), do: codigo in @codigos
  def direccion(codigo) when codigo in ~w(ar ur dv fa ckb prs ps), do: "rtl"
  def direccion(_), do: "ltr"

  # El árbol de lenguas del selector: familia, rama e idiomas de la página en cada rama.
  # Los nombres de familias y ramas van en español, inglés y alemán; en los demás, en inglés.
  @arbol [
    {%{"es" => "Indoeuropea", "en" => "Indo-European", "de" => "Indogermanisch"},
     [
       {%{"es" => "Románicas", "en" => "Romance", "de" => "Romanisch"}, ~w(es ca pt fr it ro)},
       {%{"es" => "Germánicas", "en" => "Germanic", "de" => "Germanisch"}, ~w(en de gsw wae)},
       {%{"es" => "Eslavas", "en" => "Slavic", "de" => "Slawisch"}, ~w(ru uk pl mk)},
       {%{"es" => "Indoarias", "en" => "Indo-Aryan", "de" => "Indoarisch"}, ~w(hi ur dv)},
       {%{"es" => "Iranias", "en" => "Iranian", "de" => "Iranisch"}, ~w(fa prs ps ku ckb)}
     ]},
    {%{"es" => "Drávida", "en" => "Dravidian", "de" => "Dravidisch"}, [{nil, ~w(ta)}]},
    {%{"es" => "Nigerocongoleña", "en" => "Niger–Congo", "de" => "Niger-Kongo"}, [{nil, ~w(tw)}]},
    {%{"es" => "Afroasiática", "en" => "Afro-Asiatic", "de" => "Afroasiatisch"},
     [{%{"es" => "Semíticas", "en" => "Semitic", "de" => "Semitisch"}, ~w(ar am ti)}]},
    {%{"es" => "Sinotibetana", "en" => "Sino-Tibetan", "de" => "Sinotibetisch"},
     [{%{"es" => "Sínicas", "en" => "Sinitic", "de" => "Sinitisch"}, ~w(zh)}]},
    {%{"es" => "Japónica", "en" => "Japonic", "de" => "Japanisch-Ryūkyū"}, [{nil, ~w(ja)}]},
    {%{"es" => "Coreánica", "en" => "Koreanic", "de" => "Koreanisch"}, [{nil, ~w(ko)}]}
  ]

  # Por qué palabras se encuentra cada idioma al escribir en el buscador, además de su nombre.
  @busca %{
    "es" => "español castellano spanish spanisch espagnol",
    "ca" => "català catalán catalan katalanisch valencià",
    "pt" => "português portugués portuguese portugiesisch brasil",
    "fr" => "français francés french französisch",
    "it" => "italiano italian italienisch",
    "ro" => "română romana rumano romanian rumänisch roumain românia moldova",
    "en" => "english inglés englisch anglais",
    "de" => "deutsch alemán german allemand hochdeutsch",
    "gsw" =>
      "lozärndütsch schwiizerdütsch schweizerdeutsch suizo alemán swiss german luzern lucerna",
    "wae" => "wallisertitsch walliserdeutsch walser lötschental wallis valais suizo alemán",
    "ru" => "русский ruso russian russisch russkiy",
    "uk" => "українська ucraniano ukrainian ukrainisch ukrainska",
    "pl" => "polski polaco polish polnisch polen polska polonia",
    "mk" => "македонски macedonio makedonski macedonian mazedonisch macédonien makedonija",
    "hi" => "हिन्दी hindi",
    "ta" => "தமிழ் tamil tamoul tamilisch tamilnadu sri lanka india",
    "ur" => "اردو urdu",
    "ku" => "kurdî kurmancî kurmanji kurdo kurdish kurdisch kurde kurdistan bakur rojava",
    "ckb" => "کوردی سۆرانی kurdî soranî sorani kurdo kurdish kurdisch kurde kurdistan başûr rojhilat",
    "prs" => "دری dari darí afgano afghan afghanisch afghanistan afganistán persa farsi",
    "ps" => "پښتو pashto pastún paschtu paschto pashtu afgano afghan afghanisch afghanistan afganistán",
    "fa" => "فارسی farsi persa persian persisch persan parsi dari iran afganistán afghanistan",
    "dv" => "ދިވެހި dhivehi divehi maldivo maldivian maldives",
    "ar" => "العربية árabe arabic arabisch arabi",
    "tw" => "twi asante ashanti akan fante ghana gana kumasi accra ak",
    "am" => "አማርኛ amárico amharic amharisch etiopía ethiopia",
    "ti" => "ትግርኛ tigriña tigrinya eritrea eritreo",
    "zh" => "中文 chino chinese chinesisch mandarín zhongwen",
    "ja" => "日本語 japonés japanese japanisch nihongo",
    "ko" => "한국어 coreano korean koreanisch hangugeo"
  }

  @doc """
  El árbol de lenguas para el selector: `[{familia, [{rama | nil, [{codigo, nombre}]}]}]`,
  con los nombres de familia y rama en el idioma de la página si los hay, y si no en inglés.
  """
  def arbol(lang) do
    en = if lang in ~w(gsw wae), do: "de", else: lang
    nombres = Map.new(@idiomas)
    di = fn textos -> textos && (textos[en] || textos["en"]) end

    for {familia, ramas} <- @arbol do
      {di.(familia),
       for({rama, codigos} <- ramas, do: {di.(rama), Enum.map(codigos, &{&1, nombres[&1]})})}
    end
  end

  # Dónde se habla cada idioma, para el globo del selector: unos pocos sitios (latitud, longitud)
  # y los países, dichos en español, inglés y alemán. No es un censo: es para que quien viene de
  # allí encuentre su idioma mirando el mapa.
  @lugares %{
    "es" => {[{40.4, -3.7}, {19.4, -99.1}, {4.7, -74.1}, {-34.6, -58.4}],
             %{"es" => "España, América Latina", "en" => "Spain, Latin America", "de" => "Spanien, Lateinamerika"}},
    "en" => {[{51.5, -0.1}, {39.0, -98.0}, {-33.9, 151.2}],
             %{"es" => "Reino Unido, EE. UU., Australia", "en" => "UK, USA, Australia", "de" => "Grossbritannien, USA, Australien"}},
    "de" => {[{52.5, 13.4}, {48.2, 16.4}],
             %{"es" => "Alemania, Austria, Suiza", "en" => "Germany, Austria, Switzerland", "de" => "Deutschland, Österreich, Schweiz"}},
    "fr" => {[{48.9, 2.3}, {-4.3, 15.3}, {14.7, -17.4}],
             %{"es" => "Francia, África occidental y central", "en" => "France, West and Central Africa", "de" => "Frankreich, West- und Zentralafrika"}},
    "it" => {[{41.9, 12.5}], %{"es" => "Italia", "en" => "Italy", "de" => "Italien"}},
    "pt" => {[{38.7, -9.1}, {-15.8, -47.9}, {-8.8, 13.2}],
             %{"es" => "Portugal, Brasil, Angola", "en" => "Portugal, Brazil, Angola", "de" => "Portugal, Brasilien, Angola"}},
    "ru" => {[{55.8, 37.6}, {55.0, 82.9}], %{"es" => "Rusia", "en" => "Russia", "de" => "Russland"}},
    "uk" => {[{50.5, 30.5}], %{"es" => "Ucrania", "en" => "Ukraine", "de" => "Ukraine"}},
    "pl" => {[{52.2, 21.0}], %{"es" => "Polonia", "en" => "Poland", "de" => "Polen"}},
    "mk" => {[{42.0, 21.4}], %{"es" => "Macedonia del Norte", "en" => "North Macedonia", "de" => "Nordmazedonien"}},
    "ca" => {[{41.4, 2.2}], %{"es" => "Cataluña, Valencia, Baleares", "en" => "Catalonia, Valencia, Balearic Islands", "de" => "Katalonien, Valencia, Balearen"}},
    "ro" => {[{44.4, 26.1}, {47.0, 28.9}], %{"es" => "Rumanía, Moldavia", "en" => "Romania, Moldova", "de" => "Rumänien, Moldau"}},
    "ja" => {[{35.7, 139.7}], %{"es" => "Japón", "en" => "Japan", "de" => "Japan"}},
    "ko" => {[{37.6, 127.0}], %{"es" => "Corea", "en" => "Korea", "de" => "Korea"}},
    "zh" => {[{39.9, 116.4}, {31.2, 121.5}], %{"es" => "China, Taiwán", "en" => "China, Taiwan", "de" => "China, Taiwan"}},
    "ar" => {[{30.0, 31.2}, {24.7, 46.7}, {33.3, 44.4}, {34.0, -6.8}],
             %{"es" => "De Marruecos a Irak", "en" => "From Morocco to Iraq", "de" => "Von Marokko bis Irak"}},
    "hi" => {[{28.6, 77.2}], %{"es" => "India", "en" => "India", "de" => "Indien"}},
    "ta" => {[{13.1, 80.3}, {9.7, 80.0}], %{"es" => "India (Tamil Nadu), Sri Lanka", "en" => "India (Tamil Nadu), Sri Lanka", "de" => "Indien (Tamil Nadu), Sri Lanka"}},
    "ur" => {[{33.7, 73.1}, {24.9, 67.0}], %{"es" => "Pakistán", "en" => "Pakistan", "de" => "Pakistan"}},
    "fa" => {[{35.7, 51.4}], %{"es" => "Irán", "en" => "Iran", "de" => "Iran"}},
    "prs" => {[{34.5, 69.2}, {34.3, 62.2}], %{"es" => "Afganistán", "en" => "Afghanistan", "de" => "Afghanistan"}},
    "ps" => {[{31.6, 65.7}, {34.0, 71.5}], %{"es" => "Afganistán, Pakistán", "en" => "Afghanistan, Pakistan", "de" => "Afghanistan, Pakistan"}},
    "ku" => {[{37.9, 40.2}, {37.05, 41.2}, {36.9, 43.0}],
             %{"es" => "Kurdistán: Turquía, Siria, norte de Irak", "en" => "Kurdistan: Turkey, Syria, northern Iraq", "de" => "Kurdistan: Türkei, Syrien, Nordirak"}},
    "ckb" => {[{35.56, 45.43}, {36.19, 44.01}, {35.3, 47.0}],
              %{"es" => "Kurdistán: Irak (Slemani, Hewlêr, Halabja), Irán", "en" => "Kurdistan: Iraq (Slemani, Hewlêr, Halabja), Iran", "de" => "Kurdistan: Irak (Slemani, Hewlêr, Halabdscha), Iran"}},
    "dv" => {[{4.2, 73.5}], %{"es" => "Maldivas", "en" => "Maldives", "de" => "Malediven"}},
    "tw" => {[{6.69, -1.62}, {5.6, -0.19}], %{"es" => "Ghana", "en" => "Ghana", "de" => "Ghana"}},
    "am" => {[{9.0, 38.75}], %{"es" => "Etiopía", "en" => "Ethiopia", "de" => "Äthiopien"}},
    "ti" => {[{15.3, 38.9}, {13.5, 39.5}], %{"es" => "Eritrea, Etiopía (Tigray)", "en" => "Eritrea, Ethiopia (Tigray)", "de" => "Eritrea, Äthiopien (Tigray)"}},
    "gsw" => {[{47.05, 8.3}], %{"es" => "Suiza (Lucerna)", "en" => "Switzerland (Lucerne)", "de" => "Schweiz (Luzern)"}},
    "wae" => {[{46.4, 7.8}], %{"es" => "Suiza (Lötschental, Valais)", "en" => "Switzerland (Lötschental, Valais)", "de" => "Schweiz (Lötschental, Wallis)"}}
  }

  @doc "Dónde se habla un idioma, para el globo: «lat,lon;lat,lon»."
  def lugar(codigo) do
    {sitios, _} = Map.get(@lugares, codigo, {[], %{}})
    Enum.map_join(sitios, ";", fn {lat, lon} -> "#{lat},#{lon}" end)
  end

  @doc "Los países donde se habla, dichos en el idioma de la página si se puede (si no, en inglés)."
  def pais(codigo, lang) do
    {_, paises} = Map.get(@lugares, codigo, {[], %{}})
    en = if lang in ~w(gsw wae), do: "de", else: lang
    paises[en] || paises["en"] || ""
  end

  @doc "Palabras por las que se encuentra un idioma en el buscador del selector."
  def busca(codigo), do: Map.get(@busca, codigo, "") <> " " <> codigo

  @doc """
  Los idiomas de la página que pide el navegador, por orden de preferencia, leídos de la
  cabecera `Accept-Language` entera: primero el código exacto (`gsw`, `ti`) y, si no,
  el idioma sin región (`de-CH` → `de`, `pt-BR` → `pt`).
  """
  def del_navegador(nil), do: []

  def del_navegador(cabecera) when is_binary(cabecera) do
    cabecera
    |> String.downcase()
    |> String.split(",", trim: true)
    |> Enum.take(20)
    |> Enum.map(fn trozo ->
      [etiqueta | resto] = trozo |> String.trim() |> String.split(";")

      peso =
        with ["q=" <> q | _] <- Enum.map(resto, &String.trim/1),
             {n, _} <- Float.parse(q) do
          n
        else
          _ -> 1.0
        end

      {String.trim(etiqueta), peso}
    end)
    |> Enum.sort_by(fn {_, peso} -> -peso end)
    |> Enum.map(fn {etiqueta, _} ->
      corta = etiqueta |> String.split("-") |> hd()
      Enum.find([etiqueta, corta], &valido?/1)
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
  end

  @doc "Todos los textos de un idioma; lo que falte cae al español."
  def textos(codigo) do
    Map.merge(@textos["es"], Map.get(@textos, codigo, %{}))
  end

  @doc "Ese texto está escrito en ese idioma (no es el español que sale cuando falta)."
  def escrito?(codigo, clave), do: Map.has_key?(Map.get(@textos, codigo, %{}), clave)
end
