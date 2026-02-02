#!/bin/bash

# Script to compile the LaTeX report

echo "Compiling LaTeX report..."
echo ""

# First pass
echo "Running pdflatex (first pass)..."
pdflatex -interaction=nonstopmode report.tex > /dev/null 2>&1

if [ $? -ne 0 ]; then
    echo "Error: First pdflatex pass failed. Running with output:"
    pdflatex -interaction=nonstopmode report.tex
    exit 1
fi

# Second pass (for references)
echo "Running pdflatex (second pass)..."
pdflatex -interaction=nonstopmode report.tex > /dev/null 2>&1

if [ $? -ne 0 ]; then
    echo "Error: Second pdflatex pass failed. Running with output:"
    pdflatex -interaction=nonstopmode report.tex
    exit 1
fi

echo ""
echo "=========================================="
echo "Compilation successful!"
echo "=========================================="
echo ""
echo "Output file: report.pdf"
echo ""

# Clean up auxiliary files
echo "Cleaning up auxiliary files..."
rm -f report.aux report.log report.out report.toc

echo "Done!"

