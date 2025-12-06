defmodule ElixirStormTest do
  use ExUnit.Case
  doctest ElixirStorm

  test "greets the world" do
    assert ElixirStorm.hello() == :world
  end
end
