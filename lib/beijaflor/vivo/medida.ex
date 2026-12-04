defmodule Beijaflor.Vivo.Medida do
  @moduledoc false
  use Ecto.Schema

  @primary_key false
  schema "sensores" do
    field :t, :integer, primary_key: true
    field :tipo, :string, primary_key: true
    field :datos, :string
  end
end
