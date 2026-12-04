defmodule Beijaflor.Temas do
  @moduledoc """
  Los temas: cada persona elige con qué aspecto ve Beija Flor.

  Un tema es tres cosas:

    * sus colores, que son variables de CSS en `priv/static/css/app.css`
      (`[data-tema="…"]{--tinta:…;--papel:…}`);
    * sus imágenes, en `priv/static/images/temas/<id>/` (`portada.webp`, …). Si un tema no
      tiene una imagen, en ese sitio sale el dibujo de siempre;
    * sus referencias, en `themes/` en la raíz del proyecto, que son solo para quien hace
      el tema y no se suben.

  Un tema con `publico: false` está guardado: no se ofrece ni se puede elegir hasta que se
  marque como público. Mientras solo haya uno público, el selector de estilo no sale.
  """

  @temas [
    %{id: "moebius", nombre: "Moebius", papel: "#FBF3E4", publico: true},
    %{id: "van-gogh", nombre: "Van Gogh", papel: "#F6EBC8", publico: false}
  ]
  @imagenes Path.expand("../../priv/static/images/temas", __DIR__)

  def defecto, do: "moebius"

  @doc "Los temas que se ofrecen para elegir."
  def ofrecidos, do: Enum.filter(@temas, & &1.publico)

  def valido?(id), do: Enum.any?(ofrecidos(), &(&1.id == id))

  @doc "El color del papel del tema, para la barra del navegador en el móvil."
  def papel(id) do
    Enum.find_value(@temas, "#FBF3E4", &(&1.id == id && &1.papel))
  end

  @doc """
  La ruta de una imagen del tema (`"portada"`, …) si existe; si no, `nil` y se usa el dibujo.
  """
  def imagen(id, nombre) do
    if valido?(id) and nombre =~ ~r/^[a-z0-9-]+$/ do
      Enum.find_value(~w(webp jpg png), fn ext ->
        ruta = Path.join([directorio_de_imagenes(), id, "#{nombre}.#{ext}"])
        File.exists?(ruta) && "/images/temas/#{id}/#{nombre}.#{ext}"
      end)
    end
  end

  defp directorio_de_imagenes do
    case :code.priv_dir(:beijaflor) do
      {:error, _} -> @imagenes
      priv -> Path.join(priv, "static/images/temas")
    end
  end
end
