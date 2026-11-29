# Anubis orientation acceptance

This pass covers all 33 imported GLBs on main at `17c3ab41c1080c5e9da1dea2339cf876ecbeafad` (not warehouse-only assets). The contract records the intended physical support, semantic up/front and original placement envelope. Source axes and correction quaternions remain null until an identifiable base/opening/front is visually confirmed. In canonical Godot space +Y is up; +Z denotes semantic front for this review, with site-specific yaw applied separately.

The workflow captures seven views per model (six signed source axes and isometric), from actual imported Godot resources. These are diagnostic renders, not gameplay frames. It records source checksums, imported bounds, projected surface areas, triangle counts and identity-fit envelope utilization. The contact sheets support a human or visual review of the object's physical base, orientation, front and geometry defects. AABB or dominant normal alone cannot establish which side is up.

High-risk models: thin grates and drain, underdesk cable trays, market crates and display tray, plate stack. Some meshes are normalized vertically despite their intended horizontal placement. Preserve original collision/fallback until the corrected candidate is reviewed in situ. Do not apply a global ninety-degree rotation or infer source front from the longest axis.

After determining a signed source basis, record exact candidate/hash, unit quaternion and visual evidence. Then fit using corrected transformed bounds, apply site yaw, validate supporting surface and collider, and capture the actual scene at player height and a close view. If no physically credible orientation exists, quarantine that candidate and retain authored fallback. Native Forward+ visual and frame-time review remains separate.
