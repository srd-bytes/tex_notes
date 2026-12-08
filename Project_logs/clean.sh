
#!/bin/bash

echo "Cleaning LaTeX auxiliary files..."

rm -f *.aux *.log *.out *.toc
rm -f *.fls *.fdb_latexmk *.synctex.gz
rm -f *.bbl *.blg *.run.xml

echo "Cleanup completed."

