defmodule Beijaflor.Pulso.Muestra do
  @moduledoc "Una medida de pulso. La clave es el momento de la medida."
  use Ecto.Schema

  @primary_key {:t, :integer, autogenerate: false}
  schema "pulso" do
    field :hr, :integer
    field :rr, :string
    field :recibido, :integer
  end
end
