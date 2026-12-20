package apps

import "testing"

func TestShippedListLoads(t *testing.T) {
	list, err := Load("../../apps.toml")
	if err != nil {
		t.Fatal(err)
	}
	if _, ok := Find(list, "libreoffice"); !ok || len(list) < 10 {
		t.Fatalf("unexpected list: %d apps", len(list))
	}
}
