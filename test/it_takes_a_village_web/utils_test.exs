defmodule ItTakesAVillageWeb.UtilsTest do
  use ExUnit.Case, async: true

  import ItTakesAVillageWeb.Utils

  describe "format_score/1" do
    test "formats whole number floats without decimals" do
      assert format_score(0.0) == "0"
      assert format_score(5.0) == "5"
      assert format_score(10.0) == "10"
    end

    test "formats decimal floats with one decimal place" do
      assert format_score(2.5) == "2.5"
      assert format_score(7.5) == "7.5"
      assert format_score(3.3) == "3.3"
    end

    test "formats integers as strings" do
      assert format_score(0) == "0"
      assert format_score(5) == "5"
      assert format_score(10) == "10"
    end

    test "returns dash for nil" do
      assert format_score(nil) == "—"
    end

    test "returns dash for other values" do
      assert format_score("invalid") == "—"
    end
  end
end
