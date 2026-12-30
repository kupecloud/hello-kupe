package app

import (
	"log/slog"
	"testing"

	"github.com/kupecloud/hello-kupe/internal/game"
)

// A connected app must get the practice fallback: without it, every game request
// fails until someone migrates the database, which a Kupe App never does.
func TestOpenGameStoreWithDatabaseUsesPractice(t *testing.T) {
	store, err := openGameStore(Config{DatabaseURL: "postgres://user:pass@127.0.0.1:1/app"}, slog.New(slog.DiscardHandler))
	if err != nil {
		t.Fatal(err)
	}
	defer store.Close()
	if _, ok := store.(*game.Practice); !ok {
		t.Fatalf("store = %T, want *game.Practice", store)
	}
}
