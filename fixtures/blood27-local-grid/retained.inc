namespace vein_responsive_grid

test "retained grid uses its panel width and keeps the fourth button through reflow" {
    let tree=vein_ui_engine.Tree.open(64u64,1000.0,360.0)
    defer vein_ui_engine.Tree.close(move tree)
    let shell=ui.FakeShell {}
    let panel=vein_ui_engine.group_id("panel")
    let grid=panel.child("grid")
    let target=grid.child("d")
    let fence=1u64
    for width in [300.0f32,332.0,331.0,400.0,300.0] {
        let plan=ui.GridPlan {columns:[ui.GridColumn {min:80.0,fraction:1.0}],max_fit:.Some(4u64)}
        tree.commit_nodes(tree.revision(),[
            vein_ui_engine.Node {key:"panel",kind:.Column,layout:ui.Box {w:.Fixed(width),h:.Hug},children:[
                vein_ui_engine.Node {key:"grid",kind:.Grid {plan:move plan},layout:ui.Box {w:.Fill,h:.Hug,gap:4.0},
                    children:[cell("a",30.0),cell("b",30.0),cell("c",30.0),
                        vein_ui_engine.Node {key:"d",kind:.Button {label:"Save",action:4u64},
                            layout:ui.Box {w:.Fill,h:.Fixed(30.0)}}]},
                cell("after",10.0)
            ]}
        ],mut shell,ui.OutlineText {})?
        confirm(mut tree,fence)
        if fence==1u64 {tree.input(.Focus {id:target})}
        assert tree.focused()==target
        let .Some(g)=tree.rect_of(grid) else {assert false;return}
        let .Some(d)=tree.rect_of(target) else {assert false;return}
        let .Some(after)=tree.rect_of(panel.child("after")) else {assert false;return}
        let offset=if width<332.0 {34.0f32} else {0.0f32}
        assert g.w==width && g.h==30.0+offset && d.y==g.y+offset
        assert d.w>=80.0 && d.x+d.w<=g.x+width && after.y==d.y+d.h
        tree.input(.Down {x:d.x+10.0,y:d.y+10.0})
        tree.input(.Up {x:d.x+10.0,y:d.y+10.0})
        assert tree.take_action()==.Some(4u64) && tree.take_action() is .None
        fence+=1u64
    }
}
