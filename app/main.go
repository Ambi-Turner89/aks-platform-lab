// demo-api: a deliberately tiny service. It proves the platform works end to end:
// image built + scanned in CI, pulled from ACR, secret read from Key Vault via workload identity.
package main

import (
	"fmt"
	"log"
	"net/http"
	"os"
	"strings"
)

func main() {
	secretFile := os.Getenv("SECRET_FILE")
	host, _ := os.Hostname()

	http.HandleFunc("/healthz", func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusOK)
		fmt.Fprintln(w, "ok")
	})

	http.HandleFunc("/", func(w http.ResponseWriter, _ *http.Request) {
		msg := "(no secret mounted)"
		if b, err := os.ReadFile(secretFile); err == nil {
			msg = strings.TrimSpace(string(b))
		}
		fmt.Fprintf(w, "pod=%s\nsecret=%s\n", host, msg)
	})

	log.Println("listening on :8080")
	log.Fatal(http.ListenAndServe(":8080", nil))
}
