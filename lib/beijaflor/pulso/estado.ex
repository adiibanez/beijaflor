defmodule Beijaflor.Pulso.Estado do
  @moduledoc false
  use Ecto.Schema

  @primary_key {:k, :string, autogenerate: false}
  schema "estado" do
    field :v, :string
  end
end
