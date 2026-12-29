defmodule Beijaflor.I18n do
  @moduledoc """
  Los textos de la página, en veintinueve idiomas, leídos de `priv/i18n/textos.json`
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
