// Package eefleetctl: substituto da Beta. O comando "updates" (servidor TUF próprio) e a flag
// --local-wix-dir são EE; aqui o comando só informa que não existe neste build.
package eefleetctl

import (
	"errors"

	"github.com/urfave/cli/v2"
)

func UpdatesCommand() *cli.Command {
	return &cli.Command{Name: "updates", Usage: "indisponível no build Beta sem ee/",
		Action: func(*cli.Context) error { return errors.New("build Beta sem ee/: comando updates indisponível") }}
}

func LocalWixDirFlag(dest *string) *cli.StringFlag {
	return &cli.StringFlag{Name: "local-wix-dir", Usage: "indisponível no build Beta sem ee/", Destination: dest}
}
