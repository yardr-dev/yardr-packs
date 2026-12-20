# yardr-packs

Connectors and lines for [yardr](https://github.com/yardr-dev/yardr) that live outside it. Each directory at the top is one connector or line, with a `connector.yaml` or `line.yaml`. Its README says what it does and `SETUP.md` walks the operator through setup.

- Apply a connector to a yard with `yardr connector apply <directory>`.
- Apply a line to a depot with `yardr line apply <directory> --depot <depot>`.

Programs can use whatever language fits them. `.yardr/test` runs yardr's check on each connector or line, then runs its own `test` program if it has one.
