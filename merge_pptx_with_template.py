"""
Merge PowerPoint content with a different template.
This script takes content from one presentation and applies the template from another.
"""

from pptx import Presentation
from pptx.util import Inches, Pt
from copy import deepcopy
import os

def merge_presentations(content_pptx, template_pptx, output_pptx):
    """
    Merge content from content_pptx with template from template_pptx.
    
    Args:
        content_pptx: Path to presentation with the content to preserve
        template_pptx: Path to presentation with the template/theme to apply
        output_pptx: Path for the output presentation
    """
    print(f"Loading content from: {content_pptx}")
    content_prs = Presentation(content_pptx)
    
    print(f"Loading template from: {template_pptx}")
    template_prs = Presentation(template_pptx)
    
    # Create a new presentation based on the template
    new_prs = Presentation(template_pptx)
    
    # Clear all slides from the template (keep just the master slides and theme)
    while len(new_prs.slides) > 0:
        rId = new_prs.slides._sldIdLst[0].rId
        new_prs.part.drop_rel(rId)
        del new_prs.slides._sldIdLst[0]
    
    print(f"Processing {len(content_prs.slides)} slides...")
    
    # Find a blank layout to use
    blank_layout = None
    for layout in new_prs.slide_layouts:
        if 'blank' in layout.name.lower() or 'content' in layout.name.lower():
            blank_layout = layout
            break
    
    # If no blank layout found, use the last one
    if blank_layout is None and len(new_prs.slide_layouts) > 0:
        blank_layout = new_prs.slide_layouts[-1]
    
    if blank_layout is None:
        print("ERROR: No slide layouts available in template!")
        return
    
    print(f"Using layout: {blank_layout.name}")
    
    # For each slide in the content presentation
    for i, content_slide in enumerate(content_prs.slides):
        print(f"  Processing slide {i+1}...")
        
        # Create new slide with the blank layout
        new_slide = new_prs.slides.add_slide(blank_layout)
        
        # Copy all non-placeholder shapes from content slide to new slide
        for shape in content_slide.shapes:
            # Deep copy the shape element and add to new slide
            el = shape.element
            newel = deepcopy(el)
            new_slide.shapes._spTree.insert_element_before(newel, 'p:extLst')
    
    print(f"Saving to: {output_pptx}")
    new_prs.save(output_pptx)
    print("Done!")

if __name__ == "__main__":
    content_file = "SQL_Server_Performance_Optimization.pptx"
    template_file = "2026-05-29 - RSA in a nutshell.pptx"
    output_file = "SQL_Server_Performance_Optimization_CustomerTemplate.pptx"
    
    if not os.path.exists(content_file):
        print(f"Error: Content file not found: {content_file}")
        exit(1)
    
    if not os.path.exists(template_file):
        print(f"Error: Template file not found: {template_file}")
        exit(1)
    
    merge_presentations(content_file, template_file, output_file)
    print(f"\nNew presentation created: {output_file}")
