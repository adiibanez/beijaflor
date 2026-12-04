defmodule Beijaflor.Contacto do
  @moduledoc """
  Cómo escribir a Beija Flor mientras ella aún no puede escuchar: a Adrián, por WhatsApp,
  Telegram o Instagram, que le pasa los mensajes.
  """

  # El teléfono (WhatsApp y Telegram), con prefijo de país, y el nombre de Instagram.
  # Con `nil` ese botón no sale.
  @telefono "+41764738690"
  @instagram "_adrianibanez_"

  @doc """
  Los sitios por los que se puede escribir: `[%{id: "whatsapp", nombre: "WhatsApp", enlace: …}, …]`.
  En WhatsApp el `saludo` va ya escrito.
  """
  def canales(saludo, telefono \\ @telefono, instagram \\ @instagram) do
    cifras = String.replace(telefono || "", ~r/\D/, "")
    usuario = String.replace(instagram || "", ~r/[^A-Za-z0-9._]/, "")

    Enum.reject(
      [
        cifras != "" &&
          %{
            id: "whatsapp",
            nombre: "WhatsApp",
            enlace: "https://wa.me/#{cifras}?text=#{URI.encode_www_form(saludo)}"
          },
        cifras != "" && %{id: "telegram", nombre: "Telegram", enlace: "https://t.me/+#{cifras}"},
        usuario != "" &&
          %{id: "instagram", nombre: "Instagram", enlace: "https://www.instagram.com/#{usuario}/"}
      ],
      &(&1 == false)
    )
  end
end
